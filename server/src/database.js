import { AsyncLocalStorage } from 'node:async_hooks';
import { Pool, types } from 'pg';

types.setTypeParser(20, (value) => {
  const number = Number(value);
  return Number.isSafeInteger(number) ? number : value;
});

// Preserve the existing camelCase API fields with quoted SQL identifiers.
function sqlText(sql) {
  return sql
    .split(/('(?:''|[^'])*'|"(?:""|[^"])*")/g)
    .map((part, index) =>
      index % 2
        ? part
        : part.replace(/\b[a-z][a-zA-Z]*[A-Z][a-zA-Z]*\b/g, (name) => '"' + name + '"')
    )
    .join('');
}

export function connectDatabase(connectionString = process.env.DATABASE_URL) {
  if (!connectionString) throw new Error('Cần cấu hình DATABASE_URL cho PostgreSQL.');
  const pool = new Pool({ connectionString, max: 10, connectionTimeoutMillis: 10000 });
  pool.on('error', (error) => console.error('PostgreSQL pool:', error.message));
  const scope = new AsyncLocalStorage();
  const db = {
    async query(sql, params = []) {
      return (scope.getStore() ?? pool).query(sqlText(sql), params);
    },
    async exec(sql) {
      await db.query(sql);
    },
    prepare(sql) {
      let text = sql;
      const named = [...text.matchAll(/(?<!:):([a-zA-Z]\w*)/g)].map((match) => match[1]);
      let n = 0;
      text = text.replace(/\?|(?<!:):[a-zA-Z]\w*/g, () => '$' + ++n);
      async function execute(args) {
        const values = named.length ? named.map((name) => args[0][name]) : args;
        return db.query(text, values);
      }
      return {
        async get(...args) {
          return (await execute(args)).rows[0];
        },
        async all(...args) {
          return (await execute(args)).rows;
        },
        async run(...args) {
          const insertion = /^\s*INSERT\s+INTO\s+(\w+)/i.exec(text);
          const idTables = new Set([
            'families',
            'users',
            'categories',
            'units',
            'auditLogs',
            'foods',
            'fridge_items',
            'shopping_lists',
            'grocery_events',
            'shopping_tasks',
            'meals',
            'recipes',
          ]);
          if (insertion && idTables.has(insertion[1]) && !/\bRETURNING\b/i.test(text))
            text += ' RETURNING id';
          const result = await execute(args);
          return { changes: result.rowCount, lastInsertRowid: result.rows[0]?.id };
        },
      };
    },
    async transaction(work) {
      if (scope.getStore()) return work();
      const client = await pool.connect();
      try {
        await client.query('BEGIN');
        // Keep check-then-write operations atomic across API processes.
        await client.query('SELECT pg_advisory_xact_lock(4788)');
        const result = await scope.run(client, work);
        await client.query('COMMIT');
        return result;
      } catch (error) {
        await client.query('ROLLBACK');
        throw error;
      } finally {
        client.release();
      }
    },
    async close() {
      await pool.end();
    },
  };
  return db;
}
