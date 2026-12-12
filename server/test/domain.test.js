import test from 'node:test';
import assert from 'node:assert/strict';
import { openDb } from '../src/core.js';
import { testDb } from './helpers.js';
import { initIdentity } from '../src/identity.js';
import { expiringItems, initDomain, routeDomain } from '../src/domain.js';
import { addDays, today } from '../src/grocery/values.js';

async function scenario(t) {
  const db = await testDb(t);
  t.after(async () => await db.close());
  await initIdentity(db);
  await initDomain(db);
  await db.exec('INSERT INTO families(id) VALUES (1),(2)');
  const users = await Promise.all(
    ['leader', 'member', 'other'].map(async (username, index) => {
      const person = {
        id: index + 1,
        username,
        groupId: index === 2 ? 2 : 1,
        isLeader: index !== 1,
        role: 'user',
      };
      await db
        .prepare(
          'INSERT INTO users (id,email,username,name,passwordHash,verified,groupId) VALUES (?,?,?,?,?,1,?)'
        )
        .run(person.id, username + '@test.invalid', username, username, 'unused', person.groupId);
      return person;
    })
  );
  const as =
    (user) =>
    async (method, url, body = {}) => {
      const [path, params] = url.split('?');
      return (
        await routeDomain({ db, method, path, query: new URLSearchParams(params), body, user })
      ).data;
    };
  const [leader, member, other] = users.map(as);
  const addFood = async (name, call = leader) =>
    await call('POST', 'food', { name, foodCategoryName: 'Rau củ', unitName: 'kg' });
  return { db, leader, member, other, addFood };
}

test('expiry window, recipe matches and consumption share the same household stock', async (t) => {
  const { leader, member, other, addFood, db } = await scenario(t);
  const day = today();
  const tomato = await addFood('Cà chua');
  await addFood('Rau');
  await addFood('Đậu');
  await addFood('Cà chua', other);
  const addStock = async (foodName, quantity, useWithin) =>
    await member('POST', 'fridge', { foodName, quantity, useWithin, location: 'Ngăn mát' });
  const item = await addStock('Cà chua', '1,5', addDays(day, 3));
  await addStock('Rau', 1, addDays(day, -1));
  await addStock('Đậu', 1, addDays(day, 4));
  assert.deepEqual(
    (await expiringItems(db, 1, day)).map((row) => row.id),
    [item.id]
  );
  assert.deepEqual(await other('GET', 'notifications'), []);
  assert.equal((await member('GET', 'fridge/Cà chua')).location, 'Ngăn mát');
  assert.equal((await member('GET', 'food?q=chua'))[0].id, tomato.id);
  const recipe = await leader('POST', 'recipe', {
    foodName: 'Cà chua',
    name: 'Canh cà chua',
    description: 'Canh gia đình',
    htmlContent: 'Nấu rau và cà chua.',
    ingredients: ['Rau', 'Cà chua'],
  });
  assert.equal(recipe.ingredientCount, 2);
  assert.equal(recipe.availableCount, 1);
  assert.deepEqual((await member('GET', 'recipe?foodId=' + tomato.id))[0].ingredients, [
    'Cà chua',
    'Rau',
  ]);
  assert.equal((await member('GET', 'recipe/suggestions'))[0].id, recipe.id);
  await assert.rejects(
    async () => await other('PUT', 'fridge', { itemId: item.id, newQuantity: 9 }),
    { status: 404 }
  );
  await member('POST', 'fridge/consume', { itemId: item.id, quantity: 0.2 });
  assert.equal((await member('GET', 'fridge/Cà chua')).quantity, 1.3);
  await assert.rejects(
    async () => await member('POST', 'fridge/consume', { itemId: item.id, quantity: 2 }),
    { status: 400 }
  );
  await leader('POST', 'fridge/consume', { itemId: item.id, quantity: '1.3' });
  assert.deepEqual(await member('GET', 'recipe/suggestions'), []);
  assert.equal((await member('GET', 'report')).consumed[0].quantity, 1.5);
  assert.deepEqual((await other('GET', 'report')).consumed, []);
  const updated = await leader('PUT', 'recipe', {
    recipeId: recipe.id,
    newFoodName: 'Đậu',
    newIngredients: ['Rau'],
  });
  assert.deepEqual(updated.ingredients, ['Đậu', 'Rau']);
  assert.equal((await member('GET', 'recipe/suggestions'))[0].availableCount, 1);
  await leader('DELETE', 'recipe', { recipeId: recipe.id });
  await leader('DELETE', 'food', { name: 'Cà chua' });
  assert.equal((await member('GET', 'report')).consumed[0].foodName, 'Cà chua');
});

test('family collaboration, batch rollback, idempotent purchase marking and historical totals', async (t) => {
  const { leader, member, other, addFood, db } = await scenario(t);
  const day = today();
  await addFood('Cà rốt');
  await addFood('Bí đỏ');
  await assert.rejects(
    async () =>
      await member('POST', 'shopping', { name: 'Đi chợ', date: day, assignToUsername: 'leader' }),
    {
      status: 403,
    }
  );
  await assert.rejects(
    async () =>
      await leader('POST', 'shopping', { name: 'Đi chợ', date: day, assignToUsername: 'other' }),
    {
      status: 404,
    }
  );
  const list = await leader('POST', 'shopping', {
    name: 'Đi chợ',
    date: day,
    assignToUsername: 'member',
  });
  const batch = async (tasks) => await member('POST', 'shopping/task', { listId: list.id, tasks });
  await assert.rejects(
    async () =>
      await batch([
        { foodName: 'Bí đỏ', quantity: 1 },
        { foodName: 'X', quantity: 2 },
      ]),
    { status: 404 }
  );
  assert.deepEqual(await leader('GET', 'shopping/task'), []);
  const [task] = await batch([{ foodName: 'Cà rốt', quantity: 2 }]);
  await assert.rejects(
    async () => await other('PUT', 'shopping/task', { taskId: task.id, purchased: true }),
    { status: 404 }
  );
  assert.equal((await member('GET', 'shopping/task?listId=' + list.id))[0].purchased, false);
  const update = async (changes) =>
    await member('PUT', 'shopping/task', { taskId: task.id, ...changes });
  await update({ purchased: true });
  await update({ purchased: true });
  assert.equal((await leader('GET', 'report?from=' + day + '&to=' + day)).purchased[0].quantity, 2);
  await update({ newFoodName: 'Bí đỏ', newQuantity: 5 });
  assert.equal((await leader('GET', 'report')).purchased[0].foodName, 'Bí đỏ');
  await update({ purchased: false });
  assert.deepEqual((await leader('GET', 'report')).purchased, []);
  await update({ purchased: true });
  await db.prepare('UPDATE users SET groupId=NULL WHERE id=2').run();
  assert.equal((await leader('GET', 'shopping'))[0].assignToUsername, '');
  await leader('DELETE', 'shopping', { listId: list.id });
  assert.equal((await leader('GET', 'report')).purchased[0].quantity, 5);
  assert.deepEqual(await leader('GET', 'shopping/task'), []);
  await db.exec('DELETE FROM families WHERE id=1');
  assert.equal((await db.prepare('SELECT COUNT(*) AS n FROM grocery_events').get()).n, 0);
});

test('meal dates, editing, unit preservation and family boundaries', async (t) => {
  const { leader, member, other, addFood } = await scenario(t);
  const day = '2028-02-29';
  await addFood('Gạo');
  await addFood('Trứng');
  await assert.rejects(
    async () =>
      await leader('POST', 'meal', { timestamp: '2027-02-29', name: 'sáng', foodName: 'Gạo' }),
    {
      status: 400,
    }
  );
  const plan = await member('POST', 'meal', { timestamp: day, name: 'sáng', foodName: 'Gạo' });
  assert.equal((await member('GET', 'meal?date=' + day))[0].id, plan.id);
  assert.deepEqual(await other('GET', 'meal?date=' + day), []);
  await assert.rejects(async () => await other('DELETE', 'meal', { planId: plan.id }), {
    status: 404,
  });
  await assert.rejects(async () => await member('PUT', 'food', { name: 'Gạo', newUnit: 'g' }), {
    status: 409,
  });
  const updated = await member('PUT', 'meal', {
    planId: plan.id,
    newName: 'tối',
    newTimestamp: '2028-03-01',
    newFoodName: 'Trứng',
  });
  assert.equal(updated.timestamp, '2028-03-01');
  assert.equal(updated.foodName, 'Trứng');
  assert.deepEqual(await member('GET', 'meal?date=' + day), []);
  await leader('DELETE', 'meal', { planId: plan.id });
  assert.equal((await member('PUT', 'food', { name: 'Trứng', newUnit: 'quả' })).unitName, 'quả');
});
