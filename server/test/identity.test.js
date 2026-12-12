import test from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { createApp } from '../src/server.js';
import { localVerificationEnabled } from '../src/core.js';
import { testConnection } from './helpers.js';

test('local verification requires development and a local listener or explicit opt-in', () => {
  assert.equal(localVerificationEnabled({}), true);
  assert.equal(localVerificationEnabled({ HOST: '0.0.0.0' }), false);
  assert.equal(localVerificationEnabled({ SMTP_HOST: 'mail.example' }), false);
  assert.equal(
    localVerificationEnabled({ NODE_ENV: 'production', LOCAL_VERIFICATION: '1' }),
    false
  );
});

test('account verification, session rotation, family succession and administrative access survive a restart', async (t) => {
  const previous = Object.fromEntries(
    ['NODE_ENV', 'LOCAL_VERIFICATION', 'SMTP_HOST'].map((key) => [key, process.env[key]])
  );
  process.env.NODE_ENV = 'test';
  process.env.LOCAL_VERIFICATION = '1';
  delete process.env.SMTP_HOST;
  const dir = await mkdtemp(join(tmpdir(), 'dicho-api-'));
  const connectionString = await testConnection(t);
  let app;
  let base;
  async function start() {
    app = await createApp({ connectionString, expiryWorker: false });
    app.server.listen(0, '127.0.0.1');
    await once(app.server, 'listening');
    base = 'http://127.0.0.1:' + app.server.address().port + '/it4788/';
  }
  const stop = () => new Promise((resolve) => app.server.close(resolve));
  t.after(async () => {
    if (app?.server.listening) await stop();
    await rm(dir, { recursive: true, force: true });
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  });
  await start();
  async function call(method, path, body, access, status = 200) {
    const headers = { 'Content-Type': 'application/json' };
    if (access) headers.Authorization = 'Bearer ' + access;
    const res = await fetch(base + path + '/', {
      method,
      headers,
      body: body && JSON.stringify(body),
    });
    const payload = await res.json();
    assert.equal(res.status, status, JSON.stringify(payload));
    return payload;
  }
  async function signUp(username) {
    const body = {
      name: 'Nguyễn An',
      username,
      email: username + '@example.test',
      password: 'examplePass9',
    };
    const pending = await call('POST', 'user', body);
    assert.equal(pending.code, '00035');
    await call('POST', 'user/login', body, null, 403);
    await call(
      'POST',
      'user/verify-email',
      { token: pending.data.token, code: 'invalid' },
      null,
      400
    );
    await call('POST', 'user/verify-email', {
      token: pending.data.token,
      code: pending.data.devCode,
    });
    assert.equal(
      (
        await call(
          'POST',
          'user/verify-email',
          { token: pending.data.token, code: pending.data.devCode },
          null,
          400
        )
      ).code,
      '00055'
    );
    return (await call('POST', 'user/login', body)).data;
  }
  const owner = await signUp('family1');
  const member = await signUp('family2');
  const admin = await signUp('admin1');
  await call('GET', 'admin/users', null, admin.accessToken, 403);
  await app.db.prepare("UPDATE users SET role='admin' WHERE id=?").run(admin.user.id);
  const list = (await call('GET', 'admin/users', null, admin.accessToken)).data;
  assert.equal(list.length, 3);
  assert.equal(list[0].passwordHash, undefined);
  await call('POST', 'admin/unit', { unitName: 'thùng' }, admin.accessToken);
  await call('PUT', 'admin/unit', { oldName: 'thùng', newName: 'túi' }, admin.accessToken);
  await call('DELETE', 'admin/unit', { unitName: 'túi' }, admin.accessToken);
  await call('POST', 'user/group', {}, owner.accessToken);
  await call('POST', 'user/group/add', { username: 'family2' }, owner.accessToken);
  assert.equal((await call('GET', 'user/group', null, member.accessToken)).data.length, 2);
  await call('DELETE', 'user/group', { username: 'family1' }, member.accessToken, 403);
  await call('DELETE', 'user', {}, owner.accessToken);
  const refreshed = (
    await call('POST', 'user/refresh-token', { refreshToken: member.refreshToken })
  ).data;
  assert.equal(refreshed.user.isLeader, true);
  await call('GET', 'user', null, member.accessToken, 401);
  await call('POST', 'user/refresh-token', { refreshToken: member.refreshToken }, null, 401);
  await stop();
  await start();
  const profile = (await call('GET', 'user', null, refreshed.accessToken)).data;
  assert.equal(profile.username, 'family2');
  assert.equal(profile.isLeader, true);
  await call('PUT', 'admin/users', { id: member.user.id, active: false }, admin.accessToken);
  await call('GET', 'user', null, refreshed.accessToken, 401);
  await call('PUT', 'admin/users', { id: member.user.id, active: true }, admin.accessToken);
  const active = (
    await call('POST', 'user/login', { email: profile.email, password: 'examplePass9' })
  ).data;
  await call(
    'POST',
    'user/change-password',
    { oldPassword: 'examplePass9', newPassword: 'changedPass9' },
    active.accessToken
  );
  await call('POST', 'user/login', { email: profile.email, password: 'examplePass9' }, null, 401);
  await call('POST', 'user/logout', {}, active.accessToken);
  await call('GET', 'user', null, active.accessToken, 401);
});
