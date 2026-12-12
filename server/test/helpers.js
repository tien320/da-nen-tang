import { randomUUID } from 'node:crypto';
import { openDb } from '../src/core.js';

export async function testConnection(t) {
  const root = openDb(process.env.TEST_DATABASE_URL || process.env.DATABASE_URL);
  const schema = 'test_' + randomUUID().replaceAll('-', '');
  await root.exec('CREATE SCHEMA ' + schema);
  t.after(async () => {
    await root.exec('DROP SCHEMA ' + schema + ' CASCADE');
    await root.close();
  });
  const url = new URL(process.env.TEST_DATABASE_URL || process.env.DATABASE_URL);
  url.searchParams.set('options', '-c search_path=' + schema + ',public');
  return url.toString();
}

export async function testDb(t) {
  return openDb(await testConnection(t));
}
