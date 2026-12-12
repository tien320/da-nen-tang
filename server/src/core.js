import { connectDatabase } from './database.js';

export function fail(status, code, message) {
  throw Object.assign(new Error(message), { status, code });
}

export function openDb(connectionString = process.env.DATABASE_URL) {
  return connectDatabase(connectionString);
}

// All operations inside a transaction share one PostgreSQL connection.
export async function transaction(db, work) {
  return db.transaction(work);
}

const maxBytes = 2 * 1024 * 1024;

export async function readBody(req) {
  const chunks = [];
  let length = 0;
  for await (const chunk of req) {
    length += chunk.length;
    if (length > maxBytes) fail(413, '00025', 'Dữ liệu gửi lên quá lớn.');
    chunks.push(chunk);
  }
  if (length === 0) return {};
  const buffer = Buffer.concat(chunks);
  const contentType = req.headers['content-type'] || '';
  const mime = contentType.split(';')[0].trim().toLowerCase();
  if (mime === 'application/json') {
    let data;
    try {
      data = JSON.parse(buffer.toString('utf8'));
    } catch {
      fail(400, '00025', 'Dữ liệu JSON không hợp lệ.');
    }
    if (!data || typeof data !== 'object' || Array.isArray(data))
      fail(400, '00025', 'Cần gửi đối tượng JSON.');
    return data;
  }
  if (mime === 'application/x-www-form-urlencoded')
    return Object.fromEntries(new URLSearchParams(buffer.toString('utf8')));
  if (mime === 'multipart/form-data') {
    let form;
    try {
      form = await new Response(buffer, { headers: { 'content-type': contentType } }).formData();
    } catch {
      fail(400, '00025', 'Dữ liệu biểu mẫu không hợp lệ.');
    }
    const body = Object.create(null);
    for (const [key, value] of form.entries()) {
      if (typeof value === 'string') body[key] = value;
      else {
        if (
          key !== 'image' ||
          !['image/jpeg', 'image/png', 'image/webp'].includes(value.type) ||
          value.size > 1024 * 1024
        ) {
          fail(400, '00158', 'Ảnh phải là JPEG, PNG hoặc WebP và dưới 1 MB.');
        }
        body.image =
          'data:' +
          value.type +
          ';base64,' +
          Buffer.from(await value.arrayBuffer()).toString('base64');
      }
    }
    return body;
  }
  fail(415, '00025', 'Kiểu nội dung chưa được hỗ trợ.');
}

export function localVerificationEnabled(env = process.env) {
  if (env.NODE_ENV === 'production' || env.SMTP_HOST) return false;
  if (env.LOCAL_VERIFICATION != null) return env.LOCAL_VERIFICATION === '1';
  return ['127.0.0.1', 'localhost', '::1'].includes(env.HOST || '127.0.0.1');
}
