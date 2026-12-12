import { openDb } from './core.js';
import { initIdentity } from './identity.js';

const email = process.argv[2]?.trim();
if (!email) {
  console.error('Cách dùng: npm run admin -- diachi@example.com');
  process.exitCode = 1;
} else {
  const db = await openDb();
  try {
    await initIdentity(db);
    const result = await db
      .prepare("UPDATE users SET role='admin' WHERE email=? AND active=1 AND verified=1")
      .run(email);
    if (result.changes) console.log('Đã cấp quyền quản trị cho ' + email + '.');
    else {
      console.error('Không tìm thấy tài khoản đã xác minh và đang hoạt động.');
      process.exitCode = 1;
    }
  } finally {
    await db.close();
  }
}
