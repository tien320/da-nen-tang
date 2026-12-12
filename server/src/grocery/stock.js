import { fail } from '../core.js';
import {
  addDays,
  change,
  date,
  findFood,
  id,
  optionalText,
  quantity,
  requiredText,
  result,
  today,
} from './values.js';

const foodsQuery = `SELECT f.id,f.name,c.name AS foodCategoryName,u.name AS unitName,f.image
  FROM foods f JOIN categories c ON c.id=f.categoryId JOIN units u ON u.id=f.unitId WHERE f.groupId=?`;
const fridgeQuery = `SELECT i.id,f.id AS foodId,f.name AS foodName,c.name AS foodCategoryName,u.name AS unitName,
  i.quantity,i.useWithin,i.useWithin AS expiryDate,i.location,i.note
  FROM fridge_items i JOIN foods f ON f.id=i.foodId JOIN categories c ON c.id=f.categoryId
  JOIN units u ON u.id=f.unitId WHERE f.groupId=?`;

export function expiringItems(db, groupId, dayString) {
  const start = date(dayString, '00191');
  return db
    .prepare(fridgeQuery + ' AND i.useWithin BETWEEN ? AND ? ORDER BY i.useWithin,f.name')
    .all(groupId, start, addDays(start, 3));
}

function catalog(db, table, value, code) {
  const name = requiredText(value, code);
  const row = db.prepare('SELECT id FROM ' + table + ' WHERE name=?').get(name);
  if (!row) fail(404, code, 'Không tìm thấy danh mục hoặc đơn vị đo.');
  return row.id;
}

function picture(value) {
  if (value == null || value === '') return '';
  if (
    typeof value !== 'string' ||
    value.length > 1450000 ||
    !/^data:image\/(?:jpeg|png|webp|gif);base64,[A-Za-z0-9+/]+=*$/i.test(value)
  ) {
    fail(400, '00158', 'Ảnh phải là tệp JPEG, PNG, GIF hoặc WebP tối đa 1 MB.');
  }
  return value;
}

function foodInUse(db, foodId) {
  return db
    .prepare(
      `SELECT 1 AS used FROM fridge_items WHERE foodId=:food
    UNION ALL SELECT 1 FROM shopping_tasks WHERE foodId=:food
    UNION ALL SELECT 1 FROM meals WHERE foodId=:food
    UNION ALL SELECT 1 FROM recipe_ingredients WHERE foodId=:food LIMIT 1`
    )
    .get({ food: foodId });
}

function food({ db, method, body, user, query }) {
  const g = user.groupId;
  if (method === 'GET') {
    const rows = db.prepare(foodsQuery + ' ORDER BY f.name').all(g);
    const search = (query.get('q') || '').toLocaleLowerCase('vi');
    const category = query.get('category');
    return result(
      '00188',
      rows.filter(
        (r) =>
          (!category || r.foodCategoryName === category) && r.name.toLocaleLowerCase('vi').includes(search)
      )
    );
  }
  if (method === 'POST') {
    const name = requiredText(body.name, '00148');
    if (db.prepare('SELECT 1 FROM foods WHERE groupId=? AND name=?').get(g, name))
      fail(409, '00151', 'Thực phẩm này đã tồn tại.');
    const category = catalog(db, 'categories', body.foodCategoryName, '00155');
    const unit = catalog(db, 'units', body.unitName, '00153');
    const added = db
      .prepare('INSERT INTO foods(groupId,name,categoryId,unitId,image) VALUES(?,?,?,?,?)')
      .run(g, name, category, unit, picture(body.image));
    return result('00160', db.prepare(foodsQuery + ' AND f.id=?').get(g, added.lastInsertRowid));
  }
  if (method !== 'PUT' && method !== 'DELETE') return;
  const row = findFood(db, g, body.name, method === 'PUT' ? '00167' : '00180');
  if (method === 'DELETE') {
    if (foodInUse(db, row.id))
      fail(409, '00181', 'Thực phẩm đang được dùng trong tủ lạnh, danh sách mua, lịch ăn hoặc công thức.');
    db.prepare('DELETE FROM foods WHERE id=?').run(row.id);
    return result('00184', { id: row.id });
  }
  change(body, ['newName', 'newCategory', 'newUnit', 'image'], '00163');
  const name = body.newName === undefined ? row.name : requiredText(body.newName, '00166');
  if (db.prepare('SELECT 1 FROM foods WHERE groupId=? AND name=? AND id<>?').get(g, name, row.id)) {
    fail(409, '00173', 'Tên thực phẩm này đã được dùng.');
  }
  const category =
    body.newCategory === undefined ? row.categoryId : catalog(db, 'categories', body.newCategory, '00171');
  const unit = body.newUnit === undefined ? row.unitId : catalog(db, 'units', body.newUnit, '00169');
  if (unit !== row.unitId && foodInUse(db, row.id))
    fail(409, '00165', 'Thực phẩm đang được sử dụng. Hãy tạo thực phẩm riêng nếu cần đơn vị khác.');
  db.prepare('UPDATE foods SET name=?,categoryId=?,unitId=?,image=? WHERE id=?').run(
    name,
    category,
    unit,
    body.image === undefined ? row.image : picture(body.image),
    row.id
  );
  return result('00178', db.prepare(foodsQuery + ' AND f.id=?').get(g, row.id));
}

function expiry(value, code) {
  if (
    ['number', 'string'].includes(typeof value) &&
    /^\d{1,5}$/.test(String(value)) &&
    Number(value) <= 36500
  ) {
    return addDays(today(), Number(value));
  }
  return date(value, code);
}

function itemById(db, groupId, value) {
  const row = db.prepare(fridgeQuery + ' AND i.id=?').get(groupId, id(value, '00204'));
  if (!row) fail(404, '00213', 'Không tìm thấy thực phẩm trong tủ lạnh của nhóm.');
  return row;
}

function fridge({ db, method, body, path, user }) {
  const g = user.groupId;
  if (path === 'fridge/consume' && method === 'POST') {
    const item = itemById(db, g, body.itemId);
    const amount = quantity(body.quantity, '00206');
    if (amount > item.quantity) fail(400, '00206', 'Số lượng sử dụng vượt quá số lượng trong tủ.');
    db.prepare(
      `INSERT INTO grocery_events(groupId,kind,day,foodName,unitName,quantity)
      VALUES(?,'consumed',?,?,?,?)`
    ).run(g, today(), item.foodName, item.unitName, amount);
    const remaining = Math.round((item.quantity - amount) * 1000) / 1000;
    if (remaining === 0) db.prepare('DELETE FROM fridge_items WHERE id=?').run(item.id);
    else db.prepare('UPDATE fridge_items SET quantity=? WHERE id=?').run(remaining, item.id);
    return result('00216', { id: item.id, consumed: amount, remaining });
  }
  if (path !== 'fridge') {
    if (method !== 'GET' || !path.startsWith('fridge/')) return;
    const item = db.prepare(fridgeQuery + ' AND f.name=?').get(g, path.slice('fridge/'.length));
    if (!item) fail(404, '00234', 'Không tìm thấy thực phẩm trong tủ lạnh của nhóm.');
    return result('00237', item);
  }
  if (method === 'GET')
    return result('00228', db.prepare(fridgeQuery + ' ORDER BY i.useWithin,f.name').all(g));
  if (method === 'POST') {
    const selected = findFood(db, g, body.foodName, '00194');
    if (db.prepare('SELECT 1 FROM fridge_items WHERE foodId=?').get(selected.id))
      fail(409, '00199', 'Thực phẩm này đã có trong tủ lạnh.');
    const added = db
      .prepare('INSERT INTO fridge_items(foodId,quantity,useWithin,location,note) VALUES(?,?,?,?,?)')
      .run(
        selected.id,
        quantity(body.quantity, '00192'),
        expiry(body.useWithin, '00191'),
        optionalText(body.location, '00193', 160),
        optionalText(body.note, '00193')
      );
    return result('00202', itemById(db, g, Number(added.lastInsertRowid)));
  }
  if (method === 'DELETE') {
    const item =
      body.itemId === undefined
        ? db.prepare(fridgeQuery + ' AND f.name=?').get(g, requiredText(body.foodName, '00217'))
        : itemById(db, g, body.itemId);
    if (!item) fail(404, '00221', 'Không tìm thấy thực phẩm trong tủ lạnh của nhóm.');
    db.prepare('DELETE FROM fridge_items WHERE id=?').run(item.id);
    return result('00224', { id: item.id });
  }
  if (method !== 'PUT') return;
  const item = itemById(db, g, body.itemId);
  change(body, ['newFoodName', 'newQuantity', 'newUseWithin', 'newLocation', 'newNote'], '00204x');
  const newFoodId =
    body.newFoodName === undefined ? item.foodId : findFood(db, g, body.newFoodName, '00214x').id;
  if (db.prepare('SELECT 1 FROM fridge_items WHERE foodId=? AND id<>?').get(newFoodId, item.id))
    fail(409, '00199', 'Thực phẩm này đã có trong tủ lạnh.');
  db.prepare('UPDATE fridge_items SET foodId=?,quantity=?,useWithin=?,location=?,note=? WHERE id=?').run(
    newFoodId,
    body.newQuantity === undefined ? item.quantity : quantity(body.newQuantity, '00206'),
    body.newUseWithin === undefined ? item.useWithin : expiry(body.newUseWithin, '00205'),
    body.newLocation === undefined ? item.location : optionalText(body.newLocation, '00207', 160),
    body.newNote === undefined ? item.note : optionalText(body.newNote, '00207'),
    item.id
  );
  return result('00216', itemById(db, g, item.id));
}

export function stock(ctx) {
  if (ctx.path === 'food') return food(ctx);
  if (ctx.path === 'notifications' && ctx.method === 'GET')
    return result('00228', expiringItems(ctx.db, ctx.user.groupId, today()));
  if (ctx.path === 'fridge' || ctx.path.startsWith('fridge/')) return fridge(ctx);
}
