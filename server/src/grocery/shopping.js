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

const listsQuery = `SELECT l.id,l.name,l.assigneeId,l.creatorId,COALESCE(u.username,'') AS assignToUsername,l.date,l.note
  FROM shopping_lists l LEFT JOIN users u ON u.id=l.assigneeId WHERE l.groupId=?`;
const tasksQuery = `SELECT t.id,t.listId,t.foodId,f.name AS foodName,u.name AS unitName,t.quantity,t.purchaseId
  FROM shopping_tasks t JOIN shopping_lists l ON l.id=t.listId JOIN foods f ON f.id=t.foodId JOIN units u ON u.id=f.unitId
  WHERE l.groupId=?`;

async function listById(db, groupId, value) {
  const row = await db.prepare(listsQuery + ' AND l.id=?').get(groupId, id(value, '00251'));
  if (!row) fail(404, '00260', 'Không tìm thấy danh sách mua sắm của nhóm.');
  return row;
}

async function assignee(db, user, value) {
  const name = requiredText(value, '00240');
  const member = await db
    .prepare('SELECT id FROM users WHERE groupId=? AND username=?')
    .get(user.groupId, name);
  if (!member) fail(404, '00245', 'Thành viên này không có trong nhóm.');
  if (!user.isLeader && member.id !== user.id)
    fail(403, '00246', 'Chỉ trưởng nhóm có thể phân công cho người khác.');
  return member.id;
}

async function lists({ db, method, user, body }) {
  const g = user.groupId;
  if (method === 'GET')
    return result('00292', await db.prepare(listsQuery + ' ORDER BY l.date DESC,l.id DESC').all(g));
  if (method === 'POST') {
    const assigned =
      body.assignToUsername === undefined
        ? user.id
        : await assignee(db, user, body.assignToUsername);
    const added = await db
      .prepare(
        'INSERT INTO shopping_lists(groupId,name,assigneeId,creatorId,date,note) VALUES(?,?,?,?,?,?)'
      )
      .run(
        g,
        requiredText(body.name, '00239'),
        assigned,
        user.id,
        date(body.date, '00242'),
        optionalText(body.note, '00241')
      );
    return result('00249', await listById(db, g, Number(added.lastInsertRowid)));
  }
  if (method !== 'DELETE' && method !== 'PUT') return;
  const list = await listById(db, g, body.listId);
  if (!user.isLeader && list.creatorId !== user.id && list.assigneeId !== user.id) {
    fail(
      403,
      '00261',
      'Chỉ trưởng nhóm, người tạo hoặc người được giao mới được thay đổi danh sách này.'
    );
  }
  if (method === 'DELETE') {
    await db.prepare('DELETE FROM shopping_lists WHERE id=?').run(list.id);
    return result('00275', { id: list.id });
  }
  change(body, ['newName', 'newAssignToUsername', 'newDate', 'newNote'], '00252');
  let assigned = list.assigneeId;
  if (
    body.newAssignToUsername !== undefined &&
    body.newAssignToUsername !== list.assignToUsername
  ) {
    if (!user.isLeader) fail(403, '00263', 'Chỉ trưởng nhóm có thể phân công lại danh sách.');
    assigned = await assignee(db, user, body.newAssignToUsername);
  }
  await db
    .prepare('UPDATE shopping_lists SET name=?,assigneeId=?,date=?,note=? WHERE id=?')
    .run(
      body.newName === undefined ? list.name : requiredText(body.newName, '00253'),
      assigned,
      body.newDate === undefined ? list.date : date(body.newDate, '00256'),
      body.newNote === undefined ? list.note : optionalText(body.newNote, '00255'),
      list.id
    );
  return result('00266', await listById(db, g, list.id));
}

function taskRow(row) {
  const { purchaseId, ...fields } = row;
  return { ...fields, purchased: purchaseId !== null };
}

async function taskById(db, g, value) {
  const task = await db.prepare(tasksQuery + ' AND t.id=?').get(g, id(value, '00301'));
  if (!task) fail(404, '00306', 'Không tìm thấy mặt hàng trong danh sách của nhóm.');
  return task;
}

async function rejectDuplicate(db, listId, foodId, exceptId = 0) {
  if (
    await db
      .prepare('SELECT id FROM shopping_tasks WHERE listId=? AND foodId=? AND id<>?')
      .get(listId, foodId, exceptId)
  ) {
    fail(409, '00309', 'Thực phẩm này đã có trong danh sách mua sắm.');
  }
}

function purchasedFlag(value) {
  if (value === true || value === 'true' || value === '1' || value === 1) return true;
  if (value === false || value === 'false' || value === '0' || value === 0) return false;
  fail(400, '00302', 'Trạng thái mua phải là true hoặc false.');
}

async function tasks({ db, method, user, body, query }) {
  const g = user.groupId;
  if (method === 'GET') {
    const listId = query.get('listId');
    if (listId !== null) await listById(db, g, listId);
    const rows =
      listId === null
        ? await db.prepare(tasksQuery + ' ORDER BY t.listId,t.id').all(g)
        : await db.prepare(tasksQuery + ' AND t.listId=? ORDER BY t.id').all(g, Number(listId));
    return result('00292', rows.map(taskRow));
  }
  if (method === 'POST') {
    const list = await listById(db, g, body.listId);
    if (!Array.isArray(body.tasks) || !body.tasks.length || body.tasks.length > 200) {
      fail(400, '00278', 'Danh sách cần có từ 1 đến 200 mặt hàng.');
    }
    const insert = db.prepare('INSERT INTO shopping_tasks(listId,foodId,quantity) VALUES(?,?,?)');
    const added = [];
    for (const item of body.tasks) {
      if (!item || typeof item !== 'object') fail(400, '00279', 'Mặt hàng không hợp lệ.');
      const food = await findFood(db, g, item.foodName, '00285');
      await rejectDuplicate(db, list.id, food.id);
      const inserted = await insert.run(list.id, food.id, quantity(item.quantity, '00279'));
      added.push(taskRow(await taskById(db, g, Number(inserted.lastInsertRowid))));
    }
    return result('00287', added);
  }
  if (method !== 'PUT' && method !== 'DELETE') return;
  const task = await taskById(db, g, body.taskId);
  if (method === 'DELETE') {
    await db.prepare('DELETE FROM shopping_tasks WHERE id=?').run(task.id);
    return result('00299', { id: task.id });
  }
  change(body, ['newFoodName', 'newQuantity', 'purchased'], '00302');
  const newFoodId =
    body.newFoodName === undefined
      ? task.foodId
      : (await findFood(db, g, body.newFoodName, '00308')).id;
  await rejectDuplicate(db, task.listId, newFoodId, task.id);
  const amount =
    body.newQuantity === undefined ? task.quantity : quantity(body.newQuantity, '00304');
  const purchased =
    body.purchased === undefined ? task.purchaseId !== null : purchasedFlag(body.purchased);
  let purchaseId = task.purchaseId;
  if (purchased && (purchaseId === null || newFoodId !== task.foodId || amount !== task.quantity)) {
    const food = await db
      .prepare(
        'SELECT f.name,u.name AS unit FROM foods f JOIN units u ON u.id=f.unitId WHERE f.id=?'
      )
      .get(newFoodId);
    if (purchaseId === null) {
      const event = await db
        .prepare(
          `INSERT INTO grocery_events(groupId,kind,day,foodName,unitName,quantity)
        VALUES(?,'purchased',?,?,?,?)`
        )
        .run(g, today(), food.name, food.unit, amount);
      purchaseId = Number(event.lastInsertRowid);
    } else {
      await db
        .prepare('UPDATE grocery_events SET foodName=?,unitName=?,quantity=? WHERE id=?')
        .run(food.name, food.unit, amount, purchaseId);
    }
  } else if (!purchased && purchaseId !== null) {
    await db.prepare('DELETE FROM grocery_events WHERE id=?').run(purchaseId);
    purchaseId = null;
  }
  await db
    .prepare('UPDATE shopping_tasks SET foodId=?,quantity=?,purchaseId=? WHERE id=?')
    .run(newFoodId, amount, purchaseId, task.id);
  return result('00312', taskRow(await taskById(db, g, task.id)));
}

export async function shopping(ctx) {
  if (ctx.path === 'shopping') return await lists(ctx);
  if (ctx.path === 'shopping/task') return await tasks(ctx);
}

export async function report({ db, method, path, user, query }) {
  if (path !== 'report' || method !== 'GET') return;
  const to = date(query.get('to') ?? today(), '00242');
  const from = date(query.get('from') ?? addDays(to, -29), '00242');
  if (from > to) fail(400, '00242', 'Ngày bắt đầu cần bằng hoặc trước ngày kết thúc.');
  const summary =
    db.prepare(`SELECT foodName,unitName,ROUND(SUM(quantity)::numeric,3)::double precision AS quantity FROM grocery_events
    WHERE groupId=? AND kind=? AND day BETWEEN ? AND ? GROUP BY foodName,unitName ORDER BY foodName,unitName`);
  return result('00098', {
    from,
    to,
    purchased: await summary.all(user.groupId, 'purchased', from, to),
    consumed: await summary.all(user.groupId, 'consumed', from, to),
  });
}
