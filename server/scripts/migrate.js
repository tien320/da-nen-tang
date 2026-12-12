import { createApp } from '../src/server.js';
const { db } = await createApp({ expiryWorker: false });
await db.close();
console.log('PostgreSQL schema đã sẵn sàng.');
