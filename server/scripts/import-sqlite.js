import { DatabaseSync } from 'node:sqlite';
import { resolve } from 'node:path';
import { createApp } from '../src/server.js';

const source = resolve(process.argv[2] || 'data/dicho.sqlite');
const sqlite = new DatabaseSync(source, { readOnly: true });
sqlite.exec('BEGIN');
const { db } = await createApp({ expiryWorker: false });
const tables = [
  'families',
  'users',
  'categories',
  'units',
  'settings',
  'sessions',
  'challenges',
  'auditLogs',
  'foods',
  'fridge_items',
  'shopping_lists',
  'grocery_events',
  'shopping_tasks',
  'meals',
  'recipes',
  'recipe_ingredients',
  'devices',
  'expiry_deliveries',
];
try {
  await db.transaction(async () => {
    if (await db.prepare('SELECT 1 FROM users LIMIT 1').get()) {
      throw new Error('Chỉ nhập vào PostgreSQL mới chưa có tài khoản.');
    }
    await db.exec('DELETE FROM categories; DELETE FROM units; DELETE FROM settings');
    for (const table of tables) {
      const exists = sqlite
        .prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?")
        .get(table);
      if (!exists) continue;
      const rows = sqlite.prepare('SELECT * FROM "' + table + '"').all();
      for (const row of rows) {
        const columns = Object.keys(row);
        const statement =
          'INSERT INTO "' +
          table +
          '" (' +
          columns.map((c) => '"' + c + '"').join(',') +
          ') VALUES (' +
          columns.map((_, i) => '$' + (i + 1)).join(',') +
          ')';
        await db.query(statement, Object.values(row));
      }
      const count = Number((await db.query('SELECT COUNT(*) AS n FROM "' + table + '"')).rows[0].n);
      if (count !== rows.length) throw new Error('Số bản ghi không khớp ở ' + table);
      if (rows.some((row) => Object.hasOwn(row, 'id'))) {
        await db.query(
          `SELECT setval(pg_get_serial_sequence($1,'id'),
          COALESCE((SELECT MAX(id) FROM "${table}"),1),
          EXISTS(SELECT 1 FROM "${table}"))`,
          ['"' + table + '"']
        );
      }
      console.log(table + ': ' + count);
    }
  });
  console.log('Đã nhập và đối chiếu số bản ghi.');
} finally {
  sqlite.close();
  await db.close();
}
