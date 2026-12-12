import { fail } from '../core.js';

export function requiredText(value, code, max = 160) {
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) {
    fail(400, code, 'Vui lòng kiểm tra lại nội dung đã nhập.');
  }
  return value.trim();
}

export function optionalText(value, code, max = 1500) {
  if (value == null || value === '') return '';
  return requiredText(value, code, max);
}

export function quantity(value, code) {
  if (
    !['string', 'number'].includes(typeof value) ||
    !/^\d+(?:[.,]\d{1,3})?$/.test(String(value).trim())
  ) {
    fail(400, code, 'Số lượng phải là số dương với tối đa ba chữ số thập phân.');
  }
  const n = Number(String(value).trim().replace(',', '.'));
  if (n <= 0 || n > 1000000000) fail(400, code, 'Số lượng ngoài phạm vi cho phép.');
  return n;
}

export function id(value, code) {
  const n = Number(value);
  if (!['number', 'string'].includes(typeof value) || !Number.isSafeInteger(n) || n <= 0) {
    fail(400, code, 'Mã bản ghi không hợp lệ.');
  }
  return n;
}

export function date(value, code) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    fail(400, code, 'Ngày cần có dạng YYYY-MM-DD.');
  }
  const d = new Date(value + 'T00:00:00Z');
  if (!Number.isFinite(d.valueOf()) || d.toISOString().slice(0, 10) !== value) {
    fail(400, code, 'Ngày không tồn tại.');
  }
  return value;
}

export function today() {
  return new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).format(new Date());
}

export function addDays(day, n) {
  const d = new Date(day + 'T00:00:00Z');
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}

export function change(body, keys, code) {
  if (!keys.some((k) => Object.hasOwn(body, k)))
    fail(400, code, 'Chọn ít nhất một thông tin để thay đổi.');
}

export async function findFood(db, groupId, value, code) {
  const name = requiredText(value, code);
  const row = await db.prepare('SELECT * FROM foods WHERE groupId=? AND name=?').get(groupId, name);
  if (!row) fail(404, code, 'Không tìm thấy thực phẩm trong nhóm.');
  return row;
}

export function result(code, data = {}) {
  return { code, data };
}
