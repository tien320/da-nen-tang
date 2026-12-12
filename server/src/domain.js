import { fail, transaction } from './core.js';
import { stock, expiringItems } from './grocery/stock.js';
import { shopping, report } from './grocery/shopping.js';
import { kitchen } from './grocery/kitchen.js';

export { expiringItems };

export function initDomain(db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS foods (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      groupId INTEGER NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      name TEXT NOT NULL COLLATE NOCASE,
      categoryId INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
      unitId INTEGER NOT NULL REFERENCES units(id) ON DELETE RESTRICT,
      image TEXT NOT NULL DEFAULT '',
      UNIQUE (groupId, name)
    );
    CREATE TABLE IF NOT EXISTS fridge_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      foodId INTEGER NOT NULL UNIQUE REFERENCES foods(id) ON DELETE CASCADE,
      quantity REAL NOT NULL CHECK (quantity > 0),
      useWithin TEXT NOT NULL,
      location TEXT NOT NULL,
      note TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS shopping_lists (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      groupId INTEGER NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      assigneeId INTEGER REFERENCES users(id) ON DELETE SET NULL,
      creatorId INTEGER REFERENCES users(id) ON DELETE SET NULL,
      date TEXT NOT NULL,
      note TEXT NOT NULL
    );
    CREATE INDEX IF NOT EXISTS shopping_list_group ON shopping_lists(groupId,date);
    CREATE TRIGGER IF NOT EXISTS shopping_member_leaves AFTER UPDATE OF groupId ON users
    WHEN OLD.groupId IS NOT NEW.groupId
    BEGIN
      UPDATE shopping_lists SET assigneeId=NULL WHERE assigneeId=OLD.id AND groupId=OLD.groupId;
    END;
    CREATE TABLE IF NOT EXISTS grocery_events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      groupId INTEGER NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      kind TEXT NOT NULL CHECK (kind IN ('purchased','consumed')),
      day TEXT NOT NULL,
      foodName TEXT NOT NULL,
      unitName TEXT NOT NULL,
      quantity REAL NOT NULL CHECK (quantity > 0)
    );
    CREATE INDEX IF NOT EXISTS grocery_events_by_day ON grocery_events(groupId,day);
    CREATE TABLE IF NOT EXISTS shopping_tasks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      listId INTEGER NOT NULL REFERENCES shopping_lists(id) ON DELETE CASCADE,
      foodId INTEGER NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
      quantity REAL NOT NULL CHECK (quantity > 0),
      purchaseId INTEGER REFERENCES grocery_events(id) ON DELETE SET NULL,
      UNIQUE(listId,foodId)
    );
    CREATE TABLE IF NOT EXISTS meals (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      groupId INTEGER NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      foodId INTEGER NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
      timestamp TEXT NOT NULL,
      name TEXT NOT NULL CHECK (name IN ('sáng','trưa','tối')),
      UNIQUE(groupId,timestamp,name,foodId)
    );
    CREATE TABLE IF NOT EXISTS recipes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      groupId INTEGER NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      foodId INTEGER NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      description TEXT NOT NULL,
      htmlContent TEXT NOT NULL
    );
    CREATE INDEX IF NOT EXISTS recipes_group ON recipes(groupId);
    CREATE TABLE IF NOT EXISTS recipe_ingredients (
      recipeId INTEGER NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
      foodId INTEGER NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
      PRIMARY KEY(recipeId,foodId)
    );
  `);
}

export function routeDomain(ctx) {
  const resource = ctx.path.split('/')[0];
  const endpoints = {
    food: stock,
    fridge: stock,
    notifications: stock,
    shopping,
    meal: kitchen,
    recipe: kitchen,
    report,
  };
  if (!Object.hasOwn(endpoints, resource) || ['food/unit', 'food/category'].includes(ctx.path)) return;
  if (!ctx.user?.id) fail(401, '00006', 'Vui lòng đăng nhập.');
  if (!ctx.user.groupId) fail(403, '00096', 'Vui lòng tạo hoặc tham gia một nhóm gia đình.');
  const run = () => endpoints[resource](ctx);
  return ctx.method === 'GET' ? run() : transaction(ctx.db, run);
}
