import test from 'node:test';
import assert from 'node:assert/strict';
import { openDb } from '../src/core.js';
import { initIdentity } from '../src/identity.js';
import { expiringItems, initDomain, routeDomain } from '../src/domain.js';
import { addDays, today } from '../src/grocery/values.js';

function scenario(t) {
  const db = openDb(':memory:');
  t.after(() => db.close());
  initIdentity(db);
  initDomain(db);
  db.exec('INSERT INTO families(id) VALUES (1),(2)');
  const users = ['leader', 'member', 'other'].map((username, index) => {
    const person = {
      id: index + 1,
      username,
      groupId: index === 2 ? 2 : 1,
      isLeader: index !== 1,
      role: 'user',
    };
    db.prepare(
      'INSERT INTO users (id,email,username,name,passwordHash,verified,groupId) VALUES (?,?,?,?,?,1,?)'
    ).run(person.id, username + '@test.invalid', username, username, 'unused', person.groupId);
    return person;
  });
  const as =
    (user) =>
    (method, url, body = {}) => {
      const [path, params] = url.split('?');
      return routeDomain({ db, method, path, query: new URLSearchParams(params), body, user }).data;
    };
  const [leader, member, other] = users.map(as);
  const addFood = (name, call = leader) =>
    call('POST', 'food', { name, foodCategoryName: 'Rau củ', unitName: 'kg' });
  return { db, leader, member, other, addFood };
}

test('expiry window, recipe matches and consumption share the same household stock', (t) => {
  const { leader, member, other, addFood, db } = scenario(t);
  const day = today();
  const tomato = addFood('Cà chua');
  addFood('Rau');
  addFood('Đậu');
  addFood('Cà chua', other);
  const addStock = (foodName, quantity, useWithin) =>
    member('POST', 'fridge', { foodName, quantity, useWithin, location: 'Ngăn mát' });
  const item = addStock('Cà chua', '1,5', addDays(day, 3));
  addStock('Rau', 1, addDays(day, -1));
  addStock('Đậu', 1, addDays(day, 4));
  assert.deepEqual(
    expiringItems(db, 1, day).map((row) => row.id),
    [item.id]
  );
  assert.deepEqual(other('GET', 'notifications'), []);
  assert.equal(member('GET', 'fridge/Cà chua').location, 'Ngăn mát');
  assert.equal(member('GET', 'food?q=chua')[0].id, tomato.id);
  const recipe = leader('POST', 'recipe', {
    foodName: 'Cà chua',
    name: 'Canh cà chua',
    description: 'Canh gia đình',
    htmlContent: 'Nấu rau và cà chua.',
    ingredients: ['Rau', 'Cà chua'],
  });
  assert.equal(recipe.ingredientCount, 2);
  assert.equal(recipe.availableCount, 1);
  assert.deepEqual(member('GET', 'recipe?foodId=' + tomato.id)[0].ingredients, ['Cà chua', 'Rau']);
  assert.equal(member('GET', 'recipe/suggestions')[0].id, recipe.id);
  assert.throws(() => other('PUT', 'fridge', { itemId: item.id, newQuantity: 9 }), { status: 404 });
  member('POST', 'fridge/consume', { itemId: item.id, quantity: 0.2 });
  assert.equal(member('GET', 'fridge/Cà chua').quantity, 1.3);
  assert.throws(() => member('POST', 'fridge/consume', { itemId: item.id, quantity: 2 }), { status: 400 });
  leader('POST', 'fridge/consume', { itemId: item.id, quantity: '1.3' });
  assert.deepEqual(member('GET', 'recipe/suggestions'), []);
  assert.equal(member('GET', 'report').consumed[0].quantity, 1.5);
  assert.deepEqual(other('GET', 'report').consumed, []);
  const updated = leader('PUT', 'recipe', {
    recipeId: recipe.id,
    newFoodName: 'Đậu',
    newIngredients: ['Rau'],
  });
  assert.deepEqual(updated.ingredients, ['Đậu', 'Rau']);
  assert.equal(member('GET', 'recipe/suggestions')[0].availableCount, 1);
  leader('DELETE', 'recipe', { recipeId: recipe.id });
  leader('DELETE', 'food', { name: 'Cà chua' });
  assert.equal(member('GET', 'report').consumed[0].foodName, 'Cà chua');
});

test('family collaboration, batch rollback, idempotent purchase marking and historical totals', (t) => {
  const { leader, member, other, addFood, db } = scenario(t);
  const day = today();
  addFood('Cà rốt');
  addFood('Bí đỏ');
  assert.throws(() => member('POST', 'shopping', { name: 'Đi chợ', date: day, assignToUsername: 'leader' }), {
    status: 403,
  });
  assert.throws(() => leader('POST', 'shopping', { name: 'Đi chợ', date: day, assignToUsername: 'other' }), {
    status: 404,
  });
  const list = leader('POST', 'shopping', { name: 'Đi chợ', date: day, assignToUsername: 'member' });
  const batch = (tasks) => member('POST', 'shopping/task', { listId: list.id, tasks });
  assert.throws(
    () =>
      batch([
        { foodName: 'Bí đỏ', quantity: 1 },
        { foodName: 'X', quantity: 2 },
      ]),
    { status: 404 }
  );
  assert.deepEqual(leader('GET', 'shopping/task'), []);
  const [task] = batch([{ foodName: 'Cà rốt', quantity: 2 }]);
  assert.throws(() => other('PUT', 'shopping/task', { taskId: task.id, purchased: true }), { status: 404 });
  assert.equal(member('GET', 'shopping/task?listId=' + list.id)[0].purchased, false);
  const update = (changes) => member('PUT', 'shopping/task', { taskId: task.id, ...changes });
  update({ purchased: true });
  update({ purchased: true });
  assert.equal(leader('GET', 'report?from=' + day + '&to=' + day).purchased[0].quantity, 2);
  update({ newFoodName: 'Bí đỏ', newQuantity: 5 });
  assert.equal(leader('GET', 'report').purchased[0].foodName, 'Bí đỏ');
  update({ purchased: false });
  assert.deepEqual(leader('GET', 'report').purchased, []);
  update({ purchased: true });
  db.prepare('UPDATE users SET groupId=NULL WHERE id=2').run();
  assert.equal(leader('GET', 'shopping')[0].assignToUsername, '');
  leader('DELETE', 'shopping', { listId: list.id });
  assert.equal(leader('GET', 'report').purchased[0].quantity, 5);
  assert.deepEqual(leader('GET', 'shopping/task'), []);
  db.exec('DELETE FROM families WHERE id=1');
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM grocery_events').get().n, 0);
});

test('meal dates, editing, unit preservation and family boundaries', (t) => {
  const { leader, member, other, addFood } = scenario(t);
  const day = '2028-02-29';
  addFood('Gạo');
  addFood('Trứng');
  assert.throws(() => leader('POST', 'meal', { timestamp: '2027-02-29', name: 'sáng', foodName: 'Gạo' }), {
    status: 400,
  });
  const plan = member('POST', 'meal', { timestamp: day, name: 'sáng', foodName: 'Gạo' });
  assert.equal(member('GET', 'meal?date=' + day)[0].id, plan.id);
  assert.deepEqual(other('GET', 'meal?date=' + day), []);
  assert.throws(() => other('DELETE', 'meal', { planId: plan.id }), { status: 404 });
  assert.throws(() => member('PUT', 'food', { name: 'Gạo', newUnit: 'g' }), { status: 409 });
  const updated = member('PUT', 'meal', {
    planId: plan.id,
    newName: 'tối',
    newTimestamp: '2028-03-01',
    newFoodName: 'Trứng',
  });
  assert.equal(updated.timestamp, '2028-03-01');
  assert.equal(updated.foodName, 'Trứng');
  assert.deepEqual(member('GET', 'meal?date=' + day), []);
  leader('DELETE', 'meal', { planId: plan.id });
  assert.equal(member('PUT', 'food', { name: 'Trứng', newUnit: 'quả' }).unitName, 'quả');
});
