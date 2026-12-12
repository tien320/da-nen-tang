import { DatabaseSync } from 'node:sqlite';
import { mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export function fail(status, code, message) {
  throw Object.assign(new Error(message), { status, code });
}

export function openDb(
  filename = process.env.DB_PATH || fileURLToPath(new URL('../data/dicho.sqlite', import.meta.url)),
) {
  if (filename !== ':memory:') mkdirSync(dirname(resolve(filename)), { recursive: true });
  const db = new DatabaseSync(filename);
  db.exec('PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000; PRAGMA journal_mode = WAL;');
  return db;
}

// All operations inside a transaction use the same synchronous SQLite connection.
export function transaction(db, work) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = work();
    db.exec('COMMIT');
    return result;
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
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
          'data:' + value.type + ';base64,' + Buffer.from(await value.arrayBuffer()).toString('base64');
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
