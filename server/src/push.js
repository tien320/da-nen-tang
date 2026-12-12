import { fail } from './core.js';
import { expiringItems } from './domain.js';

export async function initPush(db) {
  await db.exec(`
    CREATE TABLE IF NOT EXISTS devices (
      token TEXT PRIMARY KEY,
      userId INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
    );
    CREATE TABLE IF NOT EXISTS expiry_deliveries (
      token TEXT NOT NULL REFERENCES devices(token) ON DELETE CASCADE,
      groupId INTEGER NOT NULL,
      itemId INTEGER NOT NULL,
      expiryDate TEXT NOT NULL,
      PRIMARY KEY (token, groupId, itemId, expiryDate)
    );
  `);
}

export async function routePush({ db, method, path, body, user }) {
  if (path !== 'user/device' || !['POST', 'DELETE'].includes(method)) return;
  if (!user) fail(401, '00006', 'Vui lòng đăng nhập.');
  const token = body.token;
  if (typeof token !== 'string' || !/^[A-Za-z0-9_-]{22}$/.test(token)) {
    fail(400, '00025', 'Mã thiết bị không hợp lệ.');
  }
  if (method === 'DELETE') {
    await db.prepare('DELETE FROM devices WHERE token=? AND userId=?').run(token, user.id);
  } else {
    await db.prepare('DELETE FROM devices WHERE token=? AND userId<>?').run(token, user.id);
    await db
      .prepare('INSERT INTO devices(token,userId) VALUES (?,?) ON CONFLICT DO NOTHING')
      .run(token, user.id);
  }
  return { code: '00098', data: { registered: method === 'POST' } };
}

function localDay(now, zone) {
  try {
    return new Intl.DateTimeFormat('sv-SE', {
      timeZone: zone || 'Asia/Ho_Chi_Minh',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    }).format(now);
  } catch {
    return now.toISOString().slice(0, 10);
  }
}

export async function deliverExpiry(db, send, now = new Date()) {
  const devices = await db
    .prepare(
      `SELECT d.token, u.id AS userId, u.groupId, u.timezone
    FROM devices d JOIN users u ON u.id=d.userId
    WHERE u.active=1 AND u.verified=1 AND u.groupId IS NOT NULL`
    )
    .all();
  const seen = db.prepare(`SELECT 1 FROM expiry_deliveries
    WHERE token=? AND groupId=? AND itemId=? AND expiryDate=?`);
  const mark = db.prepare(`INSERT INTO expiry_deliveries(token,groupId,itemId,expiryDate)
    SELECT ?,?,?,? WHERE EXISTS(SELECT 1 FROM devices WHERE token=? AND userId=?) ON CONFLICT DO NOTHING`);
  const stillMember = db.prepare(`SELECT 1 FROM devices d JOIN users u ON u.id=d.userId
    WHERE d.token=? AND u.id=? AND u.groupId=? AND u.active=1 AND u.verified=1`);
  for (const { token, groupId, userId, timezone } of devices) {
    const due = [];
    for (const item of await expiringItems(db, groupId, localDay(now, timezone))) {
      if (!(await seen.get(token, groupId, item.id, item.expiryDate))) due.push(item);
    }
    if (!due.length || !(await stillMember.get(token, userId, groupId))) continue;
    try {
      await send({
        fid: token,
        data: { screen: 'fridge' },
        notification: {
          title: 'Nhắc hạn dùng',
          body:
            due.length === 1
              ? `${due[0].foodName} cần dùng trước hoặc trong ngày ${due[0].expiryDate.split('-').reverse().join('/')}.`
              : `Có ${due.length} thực phẩm sắp hết hạn. Mở tủ lạnh để xem chi tiết.`,
        },
      });
      for (const item of due)
        await mark.run(token, groupId, item.id, item.expiryDate, token, userId);
    } catch (error) {
      if (
        [
          'messaging/registration-token-not-registered',
          'messaging/invalid-registration-token',
          'messaging/installation-not-registered',
        ].includes(error.code)
      ) {
        await db.prepare('DELETE FROM devices WHERE token=? AND userId=?').run(token, userId);
      } else {
        console.warn('Chưa gửi được thông báo FCM:', error.code ?? 'unknown');
      }
    }
  }
}

export async function startExpiryWorker(db) {
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS && process.env.FCM_ENABLED !== '1')
    return () => {};
  let busy = false;
  let stopped = false;
  async function tick() {
    if (busy || stopped) return;
    busy = true;
    try {
      const { getApps, initializeApp } = await import('firebase-admin/app');
      const { getMessaging } = await import('firebase-admin/messaging');
      const messaging = getMessaging(getApps()[0] ?? initializeApp());
      if (!stopped) await deliverExpiry(db, (message) => messaging.send(message));
    } catch (error) {
      console.warn('Tác vụ nhắc hạn dùng:', error.message);
    } finally {
      busy = false;
    }
  }
  void (await tick());
  const timer = setInterval(tick, 15 * 60 * 1000);
  timer.unref();
  return () => {
    stopped = true;
    clearInterval(timer);
  };
}
