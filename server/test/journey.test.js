import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { deliverExpiry } from '../src/push.js';
import { createApp } from '../src/server.js';
import { testConnection } from './helpers.js';

test('a family plans, shops, uses its fridge and receives one expiry reminder across restarts', async (t) => {
  const dir = await mkdtemp(join(tmpdir(), 'dicho-grocery-'));
  const connectionString = await testConnection(t);
  const localEnv = ['NODE_ENV', 'LOCAL_VERIFICATION', 'SMTP_HOST'];
  const savedEnv = new Map(localEnv.map((key) => [key, process.env[key]]));
  process.env.NODE_ENV = 'test';
  process.env.LOCAL_VERIFICATION = '1';
  delete process.env.SMTP_HOST;

  let app;
  let origin;
  async function start() {
    app = await createApp({ connectionString, expiryWorker: false });
    app.server.listen(0, '127.0.0.1');
    await once(app.server, 'listening');
    origin = 'http://127.0.0.1:' + app.server.address().port + '/it4788/';
  }
  const stop = () =>
    new Promise((resolve, reject) =>
      app.server.close((error) => (error ? reject(error) : resolve()))
    );
  t.after(async () => {
    for (const [key, value] of savedEnv) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    if (app?.server.listening) await stop();
    await rm(dir, { recursive: true, force: true });
  });
  await start();

  function client(accessToken) {
    return async (method, path, body) => {
      const headers = { 'Content-Type': 'application/json' };
      if (accessToken) headers.Authorization = 'Bearer ' + accessToken;
      const response = await fetch(origin + path, { method, headers, body: JSON.stringify(body) });
      const json = await response.json();
      assert.equal(response.status, 200, method + ' ' + path + ' ' + JSON.stringify(json));
      return json.data;
    };
  }
  const anonymous = client();
  async function signUp(username, name) {
    const email = username + '@example.test';
    const password = 'local-example9';
    const { token, devCode } = await anonymous('POST', 'user/', {
      email,
      password,
      username,
      name,
    });
    await anonymous('POST', 'user/verify-email/', { token, code: devCode });
    return client((await anonymous('POST', 'user/login/', { email, password })).accessToken);
  }
  const leader = await signUp('linhng', 'Nguyễn Linh');
  const member = await signUp('binhng', 'Nguyễn Bình');
  await leader('POST', 'user/group/', {});
  await leader('POST', 'user/group/add/', { username: 'binhng' });
  assert.equal((await member('GET', 'user/group/')).length, 2);

  const adminCli = fileURLToPath(new URL('../src/admin.js', import.meta.url));
  await promisify(execFile)(process.execPath, [adminCli, 'linhng@example.test'], {
    env: { ...process.env, DATABASE_URL: connectionString },
  });
  await leader('POST', 'admin/category/', { name: 'Đậu hạt' });
  await leader('POST', 'admin/unit/', { unitName: 'gói' });
  await leader('POST', 'food/', { name: 'Đậu xanh', foodCategoryName: 'Đậu hạt', unitName: 'gói' });
  const now = new Date();
  const day = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).format(now);
  const list = await leader('POST', 'shopping/', {
    name: 'Đi chợ cuối tuần',
    assignToUsername: 'binhng',
    date: day,
    note: 'Nấu chè',
  });
  const [task] = await leader('POST', 'shopping/task/', {
    listId: list.id,
    tasks: [{ foodName: 'Đậu xanh', quantity: 2 }],
  });
  assert.equal((await member('GET', 'shopping/'))[0].assignToUsername, 'binhng');
  assert.equal(
    (await member('PUT', 'shopping/task/', { taskId: task.id, purchased: true })).purchased,
    true
  );
  const item = await member('POST', 'fridge/', {
    foodName: 'Đậu xanh',
    quantity: 2,
    useWithin: 3,
    location: 'Ngăn mát',
  });
  const recipe = await leader('POST', 'recipe/', {
    name: 'Chè đậu',
    foodName: 'Đậu xanh',
    description: 'Chè cho bữa xế',
    htmlContent: 'Ninh đậu đến khi mềm.',
  });
  assert.equal((await member('GET', 'recipe/suggestions/'))[0].id, recipe.id);
  await leader('POST', 'meal/', { foodName: 'Đậu xanh', timestamp: day, name: 'trưa' });
  assert.equal((await member('GET', 'meal/?date=' + day))[0].name, 'trưa');
  await member('POST', 'fridge/consume/', { itemId: item.id, quantity: 0.5 });

  const fid = 'eQGABcdef0123456789ABc';
  await member('POST', 'user/device/', { token: fid });
  assert.equal((await leader('GET', 'notifications/'))[0].id, item.id);
  const warn = t.mock.method(console, 'warn', () => {});
  await deliverExpiry(
    app.db,
    async () => {
      throw Object.assign(new Error('retry'), { code: 'messaging/server-unavailable' });
    },
    now
  );
  assert.equal(warn.mock.callCount(), 1);
  warn.mock.restore();
  const messages = [];
  const collect = async (message) => {
    messages.push(message);
  };
  await deliverExpiry(app.db, collect, now);
  assert.equal(messages.length, 1);
  assert.equal(messages[0].fid, fid);
  assert.match(messages[0].notification.body, /Đậu xanh/);

  await stop();
  await start();
  await deliverExpiry(app.db, collect, now);
  assert.equal(messages.length, 1);
  const stock = await leader('GET', 'fridge/' + encodeURIComponent('Đậu xanh') + '/');
  assert.equal(stock.quantity, 1.5);
  const totals = await member('GET', 'report/');
  assert.deepEqual(totals.purchased, [{ foodName: 'Đậu xanh', unitName: 'gói', quantity: 2 }]);
  assert.deepEqual(totals.consumed, [{ foodName: 'Đậu xanh', unitName: 'gói', quantity: 0.5 }]);
  assert.equal((await member('GET', 'shopping/task/?listId=' + list.id))[0].purchased, true);
  // Concurrent requests must consume one stock item once and record one purchase.
  await Promise.all([
    member('PUT', 'shopping/task/', { taskId: task.id, purchased: true }),
    member('PUT', 'shopping/task/', { taskId: task.id, purchased: true }),
  ]);
  assert.deepEqual((await member('GET', 'report/')).purchased, [
    { foodName: 'Đậu xanh', unitName: 'gói', quantity: 2 },
  ]);
  const responses = await Promise.allSettled([
    member('POST', 'fridge/consume/', { itemId: item.id, quantity: 1 }),
    member('POST', 'fridge/consume/', { itemId: item.id, quantity: 1 }),
  ]);
  assert.equal(responses.filter(row => row.status === 'fulfilled').length, 1);
  assert.equal((await member('GET', 'fridge/'))[0].quantity, 0.5);
});
