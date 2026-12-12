import { fail } from '../core.js';
import { change, date, findFood, id, requiredText, result, today } from './values.js';

const mealsQuery = `SELECT m.id,m.foodId,f.name AS foodName,m.name,m.timestamp FROM meals m
  JOIN foods f ON f.id=m.foodId WHERE m.groupId=?`;
const recipesQuery = `SELECT r.id,r.foodId,f.name AS foodName,r.name,r.description,r.htmlContent FROM recipes r
  JOIN foods f ON f.id=r.foodId WHERE r.groupId=?`;

function mealDay(value) {
  if (typeof value === 'string' && /^\d{4}-\d\d-\d\d$/.test(value)) return date(value, '00315');
  let d;
  if (['string', 'number'].includes(typeof value) && /^\d{10}(?:\d{3})?$/.test(String(value))) {
    d = new Date(Number(value) * (String(value).length === 10 ? 1000 : 1));
  } else if (
    typeof value === 'string' &&
    /^\d{4}-\d\d-\d\dT\d\d:\d\d(?::\d\d(?:\.\d{1,3})?)?(Z|[+-]\d\d:\d\d)$/.test(value)
  ) {
    date(value.slice(0, 10), '00315');
    d = new Date(value);
  }
  if (!d || !Number.isFinite(d.getTime())) fail(400, '00315', 'Ngày của bữa ăn không hợp lệ.');
  return new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).format(d);
}

function slot(value) {
  const name = requiredText(value, '00316').toLocaleLowerCase('vi');
  if (!['sáng', 'trưa', 'tối'].includes(name)) fail(400, '00316', 'Chọn bữa sáng, trưa hoặc tối.');
  return name;
}

async function meals({ db, method, user, query, body }) {
  const g = user.groupId;
  if (method === 'GET') {
    const day = query.get('date');
    const order =
      " ORDER BY m.timestamp,CASE m.name WHEN 'sáng' THEN 0 WHEN 'trưa' THEN 1 ELSE 2 END,m.id";
    const rows =
      day === null
        ? await db.prepare(mealsQuery + order).all(g)
        : await db.prepare(mealsQuery + ' AND m.timestamp=?' + order).all(g, mealDay(day));
    return result('00348', rows);
  }
  if (!['POST', 'PUT', 'DELETE'].includes(method)) return;
  let plan;
  if (method !== 'POST') {
    plan = await db.prepare(mealsQuery + ' AND m.id=?').get(g, id(body.planId, '00324'));
    if (!plan) fail(404, '00325', 'Không tìm thấy kế hoạch bữa ăn trong nhóm.');
    if (method === 'DELETE') {
      await db.prepare('DELETE FROM meals WHERE id=?').run(plan.id);
      return result('00330', { id: plan.id });
    }
    change(body, ['newName', 'newFoodName', 'newTimestamp'], '00333');
  }
  const values =
    method === 'POST'
      ? body
      : {
          name: body.newName ?? plan.name,
          foodName: body.newFoodName ?? plan.foodName,
          timestamp: body.newTimestamp ?? plan.timestamp,
        };
  const name = slot(values.name);
  const day = mealDay(values.timestamp);
  const food = await findFood(db, g, values.foodName, '00317');
  if (
    await db
      .prepare(
        'SELECT 1 FROM meals WHERE groupId=? AND timestamp=? AND name=? AND foodId=? AND id<>?'
      )
      .get(g, day, name, food.id, plan?.id ?? 0)
  ) {
    fail(409, '00316', 'Món này đã có trong bữa ăn được chọn.');
  }
  let planId = plan?.id;
  if (plan) {
    await db
      .prepare('UPDATE meals SET name=?,foodId=?,timestamp=? WHERE id=?')
      .run(name, food.id, day, plan.id);
  } else {
    planId = (
      await db
        .prepare('INSERT INTO meals(groupId,name,foodId,timestamp) VALUES(?,?,?,?)')
        .run(g, name, food.id, day)
    ).lastInsertRowid;
  }
  return result(
    plan ? '00344' : '00322',
    await db.prepare(mealsQuery + ' AND m.id=?').get(g, planId)
  );
}

async function getRecipes(db, g, { recipeId, foodId } = {}) {
  const where = [];
  const args = [g];
  if (recipeId !== undefined) {
    where.push('r.id=?');
    args.push(recipeId);
  }
  if (foodId !== undefined) {
    where.push(
      'EXISTS (SELECT 1 FROM recipe_ingredients ri WHERE ri.recipeId=r.id AND ri.foodId=?)'
    );
    args.push(foodId);
  }
  const filter = where.length ? ' AND ' + where.join(' AND ') : '';
  const rows = await db.prepare(recipesQuery + filter + ' ORDER BY r.name,r.id').all(...args);
  const ingredients = await db
    .prepare(
      `SELECT ri.recipeId,food.name,CASE WHEN i.useWithin>=? THEN 1 ELSE 0 END AS available
    FROM recipe_ingredients ri JOIN foods food ON food.id=ri.foodId JOIN recipes r ON r.id=ri.recipeId
    LEFT JOIN fridge_items i ON i.foodId=ri.foodId WHERE r.groupId=?` +
        filter +
        ' ORDER BY ri.recipeId,CASE WHEN r.foodId=food.id THEN 0 ELSE 1 END,food.name'
    )
    .all(today(), ...args);
  const byId = new Map(
    rows.map((row) => [row.id, { ...row, ingredients: [], ingredientCount: 0, availableCount: 0 }])
  );
  for (const ingredient of ingredients) {
    const recipe = byId.get(ingredient.recipeId);
    recipe.ingredients.push(ingredient.name);
    recipe.ingredientCount++;
    recipe.availableCount += ingredient.available;
  }
  return [...byId.values()];
}

async function ingredientIds(db, g, primary, names) {
  if (!Array.isArray(names) || names.length > 100)
    fail(400, '00350', 'Danh sách nguyên liệu không hợp lệ.');
  const all = new Set([primary.id]);
  for (const name of names) all.add((await findFood(db, g, name, '00354')).id);
  return [...all];
}

async function recipes({ db, method, path, user, query, body }) {
  const g = user.groupId;
  if (method === 'GET') {
    const foodId = query.has('foodId') ? id(query.get('foodId'), '00354') : undefined;
    const rows = await getRecipes(db, g, { foodId });
    if (path === 'recipe/suggestions') {
      const matches = rows.filter((row) => row.availableCount > 0);
      matches.sort(
        (a, b) =>
          b.availableCount / b.ingredientCount - a.availableCount / a.ingredientCount ||
          b.availableCount - a.availableCount ||
          a.name.localeCompare(b.name, 'vi')
      );
      return result('00378', matches);
    }
    return result('00378', rows);
  }
  if (path !== 'recipe' || !['POST', 'PUT', 'DELETE'].includes(method)) return;
  let old;
  if (method !== 'POST') {
    [old] = await getRecipes(db, g, { recipeId: id(body.recipeId, '00359') });
    if (!old) fail(404, '00365', 'Không tìm thấy công thức trong nhóm.');
    if (method === 'DELETE') {
      await db.prepare('DELETE FROM recipes WHERE id=?').run(old.id);
      return result('00376', { id: old.id });
    }
    change(
      body,
      ['newName', 'newFoodName', 'newDescription', 'newHtmlContent', 'newIngredients'],
      '00360'
    );
  }
  const values = old
    ? {
        name: body.newName ?? old.name,
        foodName: body.newFoodName ?? old.foodName,
        description: body.newDescription ?? old.description,
        htmlContent: body.newHtmlContent ?? old.htmlContent,
        ingredients: body.newIngredients ?? old.ingredients.filter((n) => n !== old.foodName),
      }
    : body;
  const name = requiredText(values.name, '00351');
  const description = requiredText(values.description, '00352', 2000);
  const instructions = requiredText(values.htmlContent, '00353', 30000);
  const primary = await findFood(db, g, values.foodName, '00354');
  const ingredients = await ingredientIds(db, g, primary, values.ingredients ?? []);
  let recipeId = old?.id;
  if (old) {
    await db
      .prepare('UPDATE recipes SET name=?,foodId=?,description=?,htmlContent=? WHERE id=?')
      .run(name, primary.id, description, instructions, old.id);
    await db.prepare('DELETE FROM recipe_ingredients WHERE recipeId=?').run(old.id);
  } else {
    recipeId = (
      await db
        .prepare(
          'INSERT INTO recipes(groupId,name,foodId,description,htmlContent) VALUES(?,?,?,?,?)'
        )
        .run(g, name, primary.id, description, instructions)
    ).lastInsertRowid;
  }
  const add = db.prepare('INSERT INTO recipe_ingredients(recipeId,foodId) VALUES(?,?)');
  for (const foodId of ingredients) await add.run(recipeId, foodId);
  return result(old ? '00370' : '00357', (await getRecipes(db, g, { recipeId }))[0]);
}

export async function kitchen(ctx) {
  if (ctx.path === 'meal') return await meals(ctx);
  if (['recipe', 'recipe/suggestions'].includes(ctx.path)) return await recipes(ctx);
}
