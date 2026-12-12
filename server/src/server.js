import http from 'node:http';
import { pathToFileURL } from 'node:url';
import { fail, localVerificationEnabled, openDb, readBody } from './core.js';
import { authenticate, initIdentity, publicRoutes, routeIdentity } from './identity.js';
import { initDomain, routeDomain } from './domain.js';
import { initPush, routePush, startExpiryWorker } from './push.js';

// Limit verification guesses, registration and password attempts per peer.
function publicRateLimit() {
  const buckets = new Map();
  let nextSweep = 0;
  return (address, route) => {
    if (route === 'POST user/logout' || route === 'POST user/refresh-token') return;
    const now = Date.now();
    if (now >= nextSweep) {
      for (const [key, row] of buckets) if (row.expires <= now) buckets.delete(key);
      nextSweep = now + 60_000;
    }
    const key = address + ' ' + route;
    let row = buckets.get(key);
    if (!row || row.expires <= now) {
      row = { count: 0, expires: now + 10 * 60_000 };
      buckets.set(key, row);
    }
    if (++row.count > 30) fail(429, '00024', 'Quá nhiều yêu cầu. Vui lòng thử lại sau.');
  };
}

export async function createApp({ connectionString, expiryWorker = true } = {}) {
  const db = await openDb(connectionString);
  try {
    await db.transaction(async () => {
      await initIdentity(db);
      await initDomain(db);
      await initPush(db);
    });
  } catch (error) {
    await db.close();
    throw error;
  }
  const limit = publicRateLimit();
  const allowedOrigins = (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean);
  const server = http.createServer(async (req, res) => {
    const origin = req.headers.origin;
    const localOrigin =
      process.env.NODE_ENV !== 'production' &&
      /^https?:\/\/(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?$/.test(origin);
    if (origin && (allowedOrigins.includes(origin) || (!allowedOrigins.length && localOrigin))) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
    }
    res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }
    try {
      const url = new URL(req.url, 'http://localhost');
      if (!url.pathname.startsWith('/it4788/')) fail(404, '404', 'Không tìm thấy đường dẫn API.');
      let path;
      try {
        path = decodeURIComponent(url.pathname.slice('/it4788/'.length)).replace(/\/+$/, '');
      } catch {
        fail(400, '00025', 'Đường dẫn không hợp lệ.');
      }
      const method = req.method;
      let result;
      if (path === 'health' && method === 'GET') {
        await db.query('SELECT 1');
        result = { code: '00098', data: { status: 'ok' } };
      } else {
        const route = method + ' ' + path;
        const anonymous = publicRoutes.has(route);
        if (anonymous) limit(req.socket.remoteAddress, route);
        const body = await readBody(req);
        const handle = async () => {
          const user = anonymous ? undefined : await authenticate(db, req.headers);
          const ctx = {
            db,
            method,
            path,
            body,
            query: url.searchParams,
            user,
            headers: req.headers,
          };
          const response =
            (await routeIdentity(ctx)) ?? (await routePush(ctx)) ?? (await routeDomain(ctx));
          if (!response) fail(404, '404', 'Không tìm thấy đường dẫn API.');
          if (user && method !== 'GET') {
            const actor = route === 'DELETE user' ? null : user.id;
            await db
              .prepare('INSERT INTO auditLogs(userId,method,path) VALUES (?,?,?)')
              .run(actor, method, path);
          }
          return response;
        };
        result = method === 'GET' || anonymous ? await handle() : await db.transaction(handle);
      }
      res.end(JSON.stringify({ message: 'Thành công.', ...result }));
    } catch (err) {
      if (err.code === '23505') {
        err.status = 409;
        err.code = '00025';
        err.message = 'Dữ liệu đã tồn tại. Vui lòng cập nhật và thử lại.';
      }
      const handled = Number.isInteger(err.status) && err.status >= 400 && err.status <= 599;
      if (!handled) console.error('Lỗi xử lý yêu cầu:', err);
      res.writeHead(handled ? err.status : 500);
      res.end(
        JSON.stringify({
          code: handled ? err.code : '00008',
          message: handled ? err.message : 'Máy chủ gặp lỗi khi xử lý yêu cầu.',
        })
      );
    }
  });
  let stopWorker;
  if (expiryWorker)
    server.once('listening', async () => {
      stopWorker = await startExpiryWorker(db);
    });
  server.once('close', async () => {
    stopWorker?.();
    await db.close();
  });
  return { server, db };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const host = process.env.HOST || '127.0.0.1';
  const port = Number(process.env.PORT || 3000);
  const { server } = await createApp();
  server.listen(port, host, () => {
    console.log(
      'Đi chợ API đang chạy tại http://' + host + ':' + server.address().port + '/it4788/'
    );
    if (localVerificationEnabled())
      console.log('Chế độ phát triển: API trả mã xác minh trực tiếp để chạy thử.');
  });
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, () => server.close());
}
