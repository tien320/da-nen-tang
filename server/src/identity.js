import { createHash, randomBytes, randomInt, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import nodemailer from 'nodemailer';
import { fail, localVerificationEnabled, transaction } from './core.js';

const deriveKey = promisify(scrypt);
const ttl = { access: 60 * 60_000, refresh: 30 * 86400_000, verification: 10 * 60_000 };
const digest = (value) => createHash('sha256').update(value).digest('hex');
const token = () => randomBytes(32).toString('base64url');
const clean = (value) => (typeof value === 'string' ? value.trim() : '');
const response = (code, data = {}) => ({ code, data });

export function initIdentity(db) {
  db.exec(
    [
      'CREATE TABLE IF NOT EXISTS families (id INTEGER PRIMARY KEY, leaderId INTEGER REFERENCES users(id) ON DELETE SET NULL)',
      "CREATE TABLE IF NOT EXISTS users (id INTEGER PRIMARY KEY, email TEXT NOT NULL COLLATE NOCASE UNIQUE, username TEXT NOT NULL COLLATE NOCASE UNIQUE, name TEXT NOT NULL, passwordHash TEXT NOT NULL, verified INTEGER NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1, role TEXT NOT NULL DEFAULT 'user', groupId INTEGER REFERENCES families(id) ON DELETE SET NULL, image TEXT, language TEXT NOT NULL DEFAULT 'vi', timezone TEXT NOT NULL DEFAULT 'Asia/Ho_Chi_Minh')",
      'CREATE TABLE IF NOT EXISTS sessions (accessHash TEXT PRIMARY KEY, refreshHash TEXT NOT NULL UNIQUE, userId INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, accessExpires INTEGER NOT NULL, refreshExpires INTEGER NOT NULL)',
      'CREATE INDEX IF NOT EXISTS sessionUser ON sessions(userId)',
      'CREATE TABLE IF NOT EXISTS challenges (tokenHash TEXT PRIMARY KEY, userId INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, codeHash TEXT NOT NULL, expires INTEGER NOT NULL, tries INTEGER NOT NULL DEFAULT 0)',
      'CREATE INDEX IF NOT EXISTS challengeUser ON challenges(userId)',
      'CREATE TABLE IF NOT EXISTS categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL COLLATE NOCASE UNIQUE)',
      'CREATE TABLE IF NOT EXISTS units (id INTEGER PRIMARY KEY, name TEXT NOT NULL COLLATE NOCASE UNIQUE)',
      'CREATE TABLE IF NOT EXISTS auditLogs (id INTEGER PRIMARY KEY, userId INTEGER REFERENCES users(id) ON DELETE SET NULL, method TEXT NOT NULL, path TEXT NOT NULL, time TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)',
      'CREATE TABLE IF NOT EXISTS settings (name TEXT PRIMARY KEY, value TEXT NOT NULL)',
    ].join(';'),
  );
  transaction(db, () => {
    if (db.prepare("SELECT 1 FROM settings WHERE name='catalogSeeded'").get()) return;
    for (const name of ['Rau củ', 'Thịt cá', 'Trái cây', 'Đồ khô', 'Đồ hộp', 'Sữa và trứng', 'Khác']) {
      db.prepare('INSERT OR IGNORE INTO categories(name) VALUES (?)').run(name);
    }
    for (const name of ['kg', 'g', 'lít', 'ml', 'quả', 'hộp', 'bó', 'cái', 'phần']) {
      db.prepare('INSERT OR IGNORE INTO units(name) VALUES (?)').run(name);
    }
    db.prepare("INSERT INTO settings VALUES ('catalogSeeded','1')").run();
  });
}

const profileQuery =
  'SELECT u.id,u.username,u.name,u.email,u.image,u.role,u.active,u.verified,u.language,u.timezone,u.groupId,COALESCE(f.leaderId=u.id,0) AS isLeader FROM users u LEFT JOIN families f ON f.id=u.groupId';
const toProfile = (row) =>
  row && { ...row, active: !!row.active, verified: !!row.verified, isLeader: !!row.isLeader };
const getProfile = (db, id) => toProfile(db.prepare(profileQuery + ' WHERE u.id=?').get(id));

function validPassword(value) {
  return typeof value === 'string' && [...value].length >= 7 && [...value].length <= 19;
}
function validName(name) {
  if (name.length < 4 || name.length > 29) fail(400, '00028', 'Vui lòng nhập họ tên từ 4 đến 29 ký tự.');
}
function validUsername(username) {
  if (!/^[a-z0-9._-]{4,14}$/i.test(username))
    fail(
      400,
      '00081',
      'Tên đăng nhập cần 4–14 ký tự chữ không dấu, số, dấu chấm, gạch dưới hoặc gạch ngang.',
    );
}
function emailValue(value) {
  const email = clean(value).toLowerCase();
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))
    fail(400, '00026', 'Địa chỉ email không hợp lệ.');
  return email;
}
async function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const hash = await deriveKey(password, salt, 64);
  return salt + ':' + hash.toString('hex');
}
async function matches(password, stored) {
  const [salt, encoded] = stored.split(':');
  return timingSafeEqual(await deriveKey(password, salt, 64), Buffer.from(encoded, 'hex'));
}

function issueSession(db, userId) {
  const accessToken = token();
  const refreshToken = token();
  const now = Date.now();
  db.prepare('DELETE FROM sessions WHERE refreshExpires <= ?').run(now);
  db.prepare('INSERT INTO sessions VALUES (?,?,?,?,?)').run(
    digest(accessToken),
    digest(refreshToken),
    userId,
    now + ttl.access,
    now + ttl.refresh,
  );
  return { accessToken, refreshToken, user: getProfile(db, userId) };
}

export function authenticate(db, headers) {
  const match = /^Bearer ([A-Za-z0-9_-]+)$/i.exec(headers.authorization || '');
  if (!match) fail(401, '00006', 'Vui lòng đăng nhập.');
  const session = db
    .prepare('SELECT userId,accessExpires FROM sessions WHERE accessHash=?')
    .get(digest(match[1]));
  if (!session || session.accessExpires <= Date.now()) fail(401, '00011', 'Phiên đã hết hạn.');
  const user = getProfile(db, session.userId);
  if (!user?.active || !user.verified) fail(403, '00017', 'Tài khoản chưa được kích hoạt.');
  return user;
}

let transporter;
async function sendCode(db, userId, email) {
  const verificationToken = token();
  const code = String(randomInt(100000, 1000000));
  const local = localVerificationEnabled();
  if (!local) {
    if (!process.env.SMTP_HOST || !process.env.MAIL_FROM)
      fail(503, '00008', 'Máy chủ chưa cấu hình gửi email xác minh.');
    transporter ??= nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: Number(process.env.SMTP_PORT || 587),
      secure: process.env.SMTP_SECURE === '1' || process.env.SMTP_PORT === '465',
      requireTLS: process.env.NODE_ENV === 'production' && process.env.SMTP_PORT !== '465',
      auth: process.env.SMTP_USER
        ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASSWORD }
        : undefined,
      connectionTimeout: 10000,
      socketTimeout: 15000,
    });
    try {
      await transporter.sendMail({
        from: process.env.MAIL_FROM,
        to: email,
        subject: 'Xác minh tài khoản Đi Chợ',
        text: 'Mã xác minh của bạn là ' + code + '. Mã có hiệu lực trong 10 phút.',
      });
    } catch {
      fail(503, '00008', 'Chưa gửi được mã. Vui lòng thử gửi lại khi dịch vụ email hoạt động.');
    }
  }
  // A resend must not invalidate another email still in transit.
  db.prepare('DELETE FROM challenges WHERE expires <= ?').run(Date.now());
  db.prepare('INSERT INTO challenges (tokenHash,userId,codeHash,expires) VALUES (?,?,?,?)').run(
    digest(verificationToken),
    userId,
    digest(verificationToken + code),
    Date.now() + ttl.verification,
  );
  return local ? { token: verificationToken, devCode: code } : { token: verificationToken };
}

async function register({ db, body }) {
  const email = emailValue(body.email);
  const name = clean(body.name);
  validName(name);
  if (!validPassword(body.password)) fail(400, '00027', 'Mật khẩu cần từ 7 đến 19 ký tự.');
  let username = clean(body.username);
  if (username) validUsername(username);
  const hash = await hashPassword(body.password);
  if (db.prepare('SELECT 1 FROM users WHERE email=?').get(email))
    fail(409, '00032', 'Email này đã đăng ký. Bạn có thể yêu cầu gửi lại mã.');
  if (username && db.prepare('SELECT 1 FROM users WHERE username=?').get(username))
    fail(409, '00084', 'Tên đăng nhập đã được sử dụng.');
  if (!username) {
    const prefix =
      email
        .split('@')[0]
        .replace(/[^a-z0-9]/gi, '')
        .slice(0, 7) || 'user';
    do {
      username = prefix + randomBytes(3).toString('hex');
    } while (db.prepare('SELECT 1 FROM users WHERE username=?').get(username));
  }
  const timezone = clean(body.timezone) || 'Asia/Ho_Chi_Minh';
  if (timezone.length > 80) fail(400, '00025', 'Múi giờ không hợp lệ.');
  const id = Number(
    db
      .prepare('INSERT INTO users(email,username,name,passwordHash,language,timezone) VALUES (?,?,?,?,?,?)')
      .run(email, username, name, hash, clean(body.language).slice(0, 12) || 'vi', timezone)
      .lastInsertRowid,
  );
  return response('00035', await sendCode(db, id, email));
}
function verify({ db, body }) {
  const verificationToken = clean(body.token);
  const code = clean(body.code);
  if (!verificationToken || !code) fail(400, '00053', 'Vui lòng nhập mã xác minh.');
  const hash = digest(verificationToken);
  const challenge = db.prepare('SELECT * FROM challenges WHERE tokenHash=?').get(hash);
  if (!challenge || challenge.expires <= Date.now() || challenge.tries >= 5)
    fail(400, '00055', 'Phiên xác minh đã hết hạn. Vui lòng yêu cầu mã mới.');
  if (challenge.codeHash !== digest(verificationToken + code)) {
    db.prepare('UPDATE challenges SET tries=tries+1 WHERE tokenHash=?').run(hash);
    fail(400, '00054', 'Mã xác minh chưa đúng.');
  }
  transaction(db, () => {
    db.prepare('UPDATE users SET verified=1 WHERE id=?').run(challenge.userId);
    db.prepare('DELETE FROM challenges WHERE userId=?').run(challenge.userId);
  });
  return response('00058');
}
async function login({ db, body }) {
  const email = emailValue(body.email);
  const user = db.prepare('SELECT id,passwordHash FROM users WHERE email=?').get(email);
  const mismatch = () => fail(401, '00045', 'Email hoặc mật khẩu chưa đúng.');
  if (!user || !validPassword(body.password) || !(await matches(body.password, user.passwordHash)))
    mismatch();
  const current = db.prepare('SELECT active,verified,passwordHash FROM users WHERE id=?').get(user.id);
  if (!current || current.passwordHash !== user.passwordHash) mismatch();
  if (!current.active) fail(403, '00043', 'Tài khoản đang bị khóa.');
  if (!current.verified) fail(403, '00044', 'Vui lòng xác minh email trước khi đăng nhập.');
  return response('00047', issueSession(db, user.id));
}
function refresh({ db, body }) {
  const raw = clean(body.refreshToken);
  if (!raw) fail(400, '00059', 'Thiếu mã làm mới.');
  return transaction(db, () => {
    const hash = digest(raw);
    const row = db.prepare('SELECT userId,refreshExpires FROM sessions WHERE refreshHash=?').get(hash);
    if (!row || row.refreshExpires <= Date.now()) fail(401, '00062', 'Phiên làm mới đã hết hạn.');
    const user = getProfile(db, row.userId);
    if (!user?.active || !user.verified) fail(401, '00063', 'Tài khoản không thể đăng nhập.');
    db.prepare('DELETE FROM sessions WHERE refreshHash=?').run(hash);
    return response('00065', issueSession(db, row.userId));
  });
}
export const publicRoutes = new Set([
  'POST user',
  'POST user/login',
  'POST user/send-verification-code',
  'POST user/verify-email',
  'POST user/refresh-token',
  'POST user/logout',
]);

function updateUser({ db, body, user }) {
  const name = body.name === undefined ? user.name : clean(body.name);
  const username = body.username === undefined ? user.username : clean(body.username);
  validName(name);
  validUsername(username);
  if (db.prepare('SELECT 1 FROM users WHERE username=? AND id!=?').get(username, user.id))
    fail(409, '00084', 'Tên đăng nhập đã được sử dụng.');
  const image = body.image === undefined ? user.image : clean(body.image) || null;
  if (
    image &&
    (!/^data:image\/(?:png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/.test(image) || image.length > 1400000)
  )
    fail(400, '00158', 'Ảnh không hợp lệ.');
  db.prepare('UPDATE users SET name=?,username=?,image=? WHERE id=?').run(name, username, image, user.id);
  return response('00086', getProfile(db, user.id));
}
async function changePassword({ db, body, user, headers }) {
  if (!validPassword(body.newPassword) || !validPassword(body.oldPassword))
    fail(400, '00069', 'Mật khẩu cần từ 7 đến 19 ký tự.');
  if (body.oldPassword === body.newPassword) fail(400, '00073', 'Mật khẩu mới phải khác mật khẩu cũ.');
  const old = db.prepare('SELECT passwordHash FROM users WHERE id=?').get(user.id).passwordHash;
  if (!(await matches(body.oldPassword, old))) fail(400, '00072', 'Mật khẩu cũ chưa đúng.');
  const next = await hashPassword(body.newPassword);
  transaction(db, () => {
    authenticate(db, headers);
    const update = db
      .prepare('UPDATE users SET passwordHash=? WHERE id=? AND passwordHash=?')
      .run(next, user.id, old);
    if (!update.changes) fail(409, '00072', 'Mật khẩu đã được thay đổi. Vui lòng đăng nhập lại.');
    db.prepare('DELETE FROM sessions WHERE userId=? AND accessHash!=?').run(
      user.id,
      digest(headers.authorization.slice(7)),
    );
  });
  return response('00076');
}

function leaveGroup(db, member) {
  if (!member.groupId) return;
  db.prepare('UPDATE users SET groupId=NULL WHERE id=?').run(member.id);
  if (member.isLeader) {
    const next = db
      .prepare('SELECT id FROM users WHERE groupId=? ORDER BY active DESC,id LIMIT 1')
      .get(member.groupId);
    if (next) db.prepare('UPDATE families SET leaderId=? WHERE id=?').run(next.id, member.groupId);
    else db.prepare('DELETE FROM families WHERE id=?').run(member.groupId);
  }
}
function groupRoute({ db, path, method, body, user }) {
  if (method === 'POST' && path === 'user/group') {
    if (user.groupId) fail(409, '00093', 'Bạn đã tham gia một nhóm.');
    return transaction(db, () => {
      const family = Number(
        db.prepare('INSERT INTO families(leaderId) VALUES (?)').run(user.id).lastInsertRowid,
      );
      db.prepare('UPDATE users SET groupId=? WHERE id=?').run(family, user.id);
      return response('00095', getProfile(db, user.id));
    });
  }
  if (!user.groupId) fail(400, '00096', 'Bạn chưa tham gia nhóm gia đình.');
  if (method === 'GET' && path === 'user/group')
    return response(
      '00098',
      db
        .prepare(profileQuery + ' WHERE u.groupId=? ORDER BY isLeader DESC,u.name,u.id')
        .all(user.groupId)
        .map(toProfile),
    );
  const username = clean(body.username);
  if (!username) fail(400, '00100', 'Vui lòng nhập tên đăng nhập của thành viên.');
  const member = toProfile(db.prepare(profileQuery + ' WHERE u.username=?').get(username));
  if (!member) fail(404, '00099x', 'Không tìm thấy người dùng.');
  if (method === 'POST' && path === 'user/group/add') {
    if (!user.isLeader) fail(403, '00104', 'Chỉ trưởng nhóm được thêm thành viên.');
    if (!member.verified || !member.active) fail(400, '00043', 'Tài khoản này chưa sẵn sàng.');
    if (member.groupId) fail(409, '00099', 'Thành viên đã tham gia một nhóm.');
    db.prepare('UPDATE users SET groupId=? WHERE id=?').run(user.groupId, member.id);
    return response('00102', getProfile(db, member.id));
  }
  if (method === 'DELETE' && path === 'user/group') {
    if (member.groupId !== user.groupId) fail(404, '00103', 'Người dùng không thuộc nhóm gia đình này.');
    if (member.id !== user.id && !user.isLeader)
      fail(403, '00104', 'Chỉ trưởng nhóm được xóa thành viên khác.');
    transaction(db, () => leaveGroup(db, member));
    return response('00106');
  }
}

const catalogs = {
  unit: {
    table: 'units',
    get: '00110',
    create: '00116',
    edit: '00122',
    delete: '00128',
    duplicate: '00113',
    missing: '00119',
  },
  category: {
    table: 'categories',
    get: '00129',
    create: '00135',
    edit: '00141',
    delete: '00146',
    duplicate: '00132',
    missing: '00138',
  },
};
function catalogRoute({ db, method, body }, type) {
  const c = catalogs[type];
  const show = (row) => (type === 'unit' ? { ...row, unitName: row.name } : row);
  if (method === 'GET')
    return response(
      c.get,
      db
        .prepare('SELECT * FROM ' + c.table + ' ORDER BY name')
        .all()
        .map(show),
    );
  const name = clean(
    method === 'PUT' ? body.oldName : type === 'unit' ? (body.unitName ?? body.name) : body.name,
  );
  if (!name || name.length > 80) fail(400, '00025', 'Tên phải dài từ 1 đến 80 ký tự.');
  const found = db.prepare('SELECT * FROM ' + c.table + ' WHERE name=?').get(name);
  if (method === 'POST') {
    if (found) fail(409, c.duplicate, 'Tên này đã có trong danh mục.');
    const id = Number(db.prepare('INSERT INTO ' + c.table + '(name) VALUES (?)').run(name).lastInsertRowid);
    return response(c.create, show({ id, name }));
  }
  if (!found) fail(404, c.missing, 'Không tìm thấy mục này.');
  if (method === 'PUT') {
    const newName = clean(body.newName);
    if (!newName || newName.length > 80) fail(400, '00025', 'Tên mới phải dài từ 1 đến 80 ký tự.');
    if (db.prepare('SELECT 1 FROM ' + c.table + ' WHERE name=? AND id!=?').get(newName, found.id))
      fail(409, c.duplicate, 'Tên mới đã được sử dụng.');
    db.prepare('UPDATE ' + c.table + ' SET name=? WHERE id=?').run(newName, found.id);
    return response(c.edit, show({ id: found.id, name: newName }));
  }
  if (method === 'DELETE') {
    try {
      db.prepare('DELETE FROM ' + c.table + ' WHERE id=?').run(found.id);
    } catch (err) {
      if (err.errcode === 787 || /FOREIGN KEY constraint failed/.test(err.message))
        fail(409, '00025', 'Mục này đang được sử dụng.');
      throw err;
    }
    return response(c.delete);
  }
}

function setActive({ db, body, user }) {
  const id = Number(body.id);
  if (!Number.isSafeInteger(id) || id < 1) fail(400, '00023', 'Mã người dùng không hợp lệ.');
  if (![true, false, 'true', 'false'].includes(body.active))
    fail(400, '00025', 'Trạng thái tài khoản không hợp lệ.');
  const active = body.active === true || body.active === 'true';
  const subject = getProfile(db, id);
  if (!subject) fail(404, '00052', 'Không tìm thấy người dùng.');
  if (!active && id === user.id) fail(409, '00017', 'Bạn không thể tự khóa tài khoản quản trị.');
  return transaction(db, () => {
    db.prepare('UPDATE users SET active=? WHERE id=?').run(Number(active), id);
    if (!active) {
      db.prepare('DELETE FROM sessions WHERE userId=?').run(id);
      if (subject.isLeader) {
        const other = db
          .prepare('SELECT id FROM users WHERE groupId=? AND active=1 AND verified=1 ORDER BY id LIMIT 1')
          .get(subject.groupId);
        if (other) db.prepare('UPDATE families SET leaderId=? WHERE id=?').run(other.id, subject.groupId);
      }
    }
    return response('00086', getProfile(db, id));
  });
}

export async function routeIdentity(ctx) {
  const { db, path, method, body, user, headers } = ctx;
  const route = method + ' ' + path;
  switch (route) {
    case 'POST user':
      return register(ctx);
    case 'POST user/verify-email':
      return verify(ctx);
    case 'POST user/login':
      return login(ctx);
    case 'POST user/refresh-token':
      return refresh(ctx);
    case 'POST user/send-verification-code': {
      const email = emailValue(body.email);
      const candidate = db.prepare('SELECT id,verified,active FROM users WHERE email=?').get(email);
      if (!candidate) fail(404, '00036', 'Chưa có tài khoản với email này.');
      if (!candidate.active) fail(403, '00043', 'Tài khoản đang bị khóa.');
      if (candidate.verified) fail(409, '00058', 'Tài khoản đã được xác minh.');
      return response('00048', await sendCode(db, candidate.id, email));
    }
    case 'POST user/logout': {
      const accessToken = /^Bearer (.+)$/i.exec(headers.authorization || '')?.[1];
      if (accessToken) db.prepare('DELETE FROM sessions WHERE accessHash=?').run(digest(accessToken));
      if (clean(body.refreshToken))
        db.prepare('DELETE FROM sessions WHERE refreshHash=?').run(digest(body.refreshToken));
      return response('00050');
    }
    case 'GET user':
      return response('00089', user);
    case 'PUT user':
      return updateUser(ctx);
    case 'POST user/change-password':
      return changePassword(ctx);
    case 'DELETE user':
      transaction(db, () => {
        leaveGroup(db, user);
        db.prepare('DELETE FROM users WHERE id=?').run(user.id);
      });
      return response('00092');
    case 'POST user/group':
    case 'GET user/group':
    case 'POST user/group/add':
    case 'DELETE user/group':
      return groupRoute(ctx);
    case 'GET food/category':
      return catalogRoute(ctx, 'category');
    case 'GET food/unit':
      return catalogRoute(ctx, 'unit');
  }
  if (!path.startsWith('admin/')) return;
  if (user.role !== 'admin') fail(403, '00017', 'Chỉ quản trị viên được truy cập.');
  if (path === 'admin/unit' || path === 'admin/category') return catalogRoute(ctx, path.slice(6));
  if (route === 'GET admin/users')
    return response(
      '00089',
      db
        .prepare(profileQuery + ' ORDER BY u.id')
        .all()
        .map(toProfile),
    );
  if (route === 'PUT admin/users') return setActive(ctx);
  if (route === 'GET admin/logs')
    return response('00109', db.prepare(`
      SELECT log.*, u.username FROM auditLogs AS log
      LEFT JOIN users AS u ON u.id=log.userId
      ORDER BY log.id DESC LIMIT 200
    `).all());
}
