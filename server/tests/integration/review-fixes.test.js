import { describe, it, expect } from 'vitest';
import { hasDb, call, newFamily } from '../helpers.js';

// Các lỗi tìm thấy khi review SRS và sản phẩm (30/11/2026).
describe.skipIf(!hasDb)('Sửa lỗi sau review', () => {
  it('L1: danh sách đã lưu trữ không sửa, xóa, đánh dấu đã mua được; mở lại thì được', async () => {
    const { leader, members: [m1] } = await newFamily(1);
    const list = (await call('post', '/shopping/', leader.token).send({ name: 'L', assignToUsername: m1.username })).body.data;
    const [t1, t2] = (await call('post', '/shopping/task/', leader.token).send({ listId: list.id, tasks: [{ foodName: 'Cam', quantity: 1 }, { foodName: 'Táo', quantity: 1 }] })).body.data;
    await call('put', '/shopping/task/done/', m1.token).send({ taskId: t2.id });
    await call('put', '/shopping/', leader.token).send({ listId: list.id, status: 'archived' });

    const done = await call('put', '/shopping/task/done/', m1.token).send({ taskId: t1.id });
    expect(done.status).toBe(409);
    expect((await call('put', '/shopping/task/done/', m1.token).send({ taskId: t2.id, done: false })).status).toBe(409);
    expect((await call('put', '/shopping/task/', m1.token).send({ taskId: t1.id, newQuantity: 5 })).status).toBe(409);
    expect((await call('delete', '/shopping/task/', leader.token).send({ taskId: t1.id })).status).toBe(409);
    // Không có gì được cộng vào tủ lạnh từ thao tác bị chặn.
    expect((await call('get', '/fridge/Cam/', leader.token)).body.data ?? []).toHaveLength(0);
    expect((await call('get', '/fridge/Táo/', leader.token)).body.data).toHaveLength(1);

    await call('put', '/shopping/', leader.token).send({ listId: list.id, status: 'active' });
    expect((await call('put', '/shopping/task/done/', m1.token).send({ taskId: t1.id })).body.data.completed).toBe(true);
  });

  it('L2: gợi ý món không coi đồ đã hết hạn là có sẵn', async () => {
    const { leader } = await newFamily();
    await call('post', '/fridge/', leader.token).send({ foodName: 'Trứng gà', quantity: 6, expiryDate: '2020-01-01' });
    await call('post', '/fridge/', leader.token).send({ foodName: 'Cà chua', quantity: 0.5, expiryDate: '2020-01-01' });
    const expired = (await call('get', '/recipe/suggest/', leader.token)).body.data;
    expect(expired.filter((s) => s.canCook)).toEqual([]);

    await call('post', '/fridge/', leader.token).send({ foodName: 'Trứng gà', quantity: 6, useWithin: 2 });
    await call('post', '/fridge/', leader.token).send({ foodName: 'Cà chua', quantity: 0.5 });
    const fresh = (await call('get', '/recipe/suggest/', leader.token)).body.data;
    expect(fresh[0].canCook).toBe(true);
    expect(fresh[0].usesExpiring).toContain('Trứng gà');
  });

  it('L3: nội dung công thức bị lọc script, thuộc tính on* và link javascript:', async () => {
    const { leader } = await newFamily();
    const dirty = '<p onclick="steal()">Luộc <b>gà</b></p><script>alert(1)</script><img src="x" onerror="alert(2)"><a href="javascript:alert(3)">xem</a><iframe src="https://evil.test"></iframe>';
    const res = await call('post', '/recipe/', leader.token).send({ name: 'Gà luộc', foodName: 'Thịt gà', htmlContent: dirty });
    expect(res.status).toBe(201);
    const html = res.body.data.htmlContent;
    expect(html).toContain('<p>Luộc <b>gà</b></p>');
    expect(html).not.toMatch(/script|onclick|onerror|javascript:|iframe/i);

    const upd = await call('put', '/recipe/', leader.token).send({ recipeId: res.body.data.id, newHtmlContent: '<h2>Bước 1</h2><script>x()</script>' });
    expect(upd.body.data.htmlContent).toBe('<h2>Bước 1</h2>');

    const onlyScript = await call('post', '/recipe/', leader.token).send({ name: 'Rỗng', foodName: 'Thịt gà', htmlContent: '<script>alert(1)</script>' });
    expect(onlyScript.status).toBe(400);
  });
});
