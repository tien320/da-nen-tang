import 'package:flutter/material.dart';

import '../api.dart';
import 'common.dart';

class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key, required this.api});
  final Api api;
  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends LoadedPage<ShoppingPage, List<List<RowData>>> {
  String filter = 'Tất cả';
  Api get api => widget.api;
  bool get leader => api.user['isLeader'] == true;
  @override
  Future<List<List<RowData>>> fetch() => Future.wait(
    [
      'shopping',
      'shopping/task',
      'food',
      'user/group',
    ].map((p) async => rows(await api.get(p))),
  );
  Future<void> listForm(List<RowData> members, [RowData? list]) async {
    final edit = list != null;
    final item = list ?? {};
    final current = str(api.user, 'username');
    final people = names(members, 'username');
    final changed = await editEntry(
      context,
      edit ? 'Sửa danh sách' : 'Tạo danh sách',
      [
        EntryField('name', 'Tên danh sách', value: str(item, 'name')),
        EntryField(
          'date',
          'Ngày đi chợ',
          type: FieldType.day,
          value: edit ? str(item, 'date') : isoDay(DateTime.now()),
        ),
        if (leader)
          EntryField(
            'assignToUsername',
            'Người đi chợ',
            type: FieldType.select,
            options: people,
            value: str(item, 'assignToUsername').isNotEmpty
                ? str(item, 'assignToUsername')
                : current,
          ),
        EntryField(
          'note',
          'Ghi chú',
          type: FieldType.paragraph,
          optional: true,
          value: str(item, 'note'),
        ),
      ],
      (v) async {
        if (edit) {
          await api.put('shopping', {
            'listId': item['id'],
            'newName': v['name'],
            'newDate': v['date'],
            'newNote': v['note'],
            if (leader) 'newAssignToUsername': v['assignToUsername'],
          });
        } else {
          await api.post('shopping', {
            ...v,
            'assignToUsername': v['assignToUsername'] ?? current,
          });
        }
      },
    );
    if (changed) reload();
  }

  Future<void> taskForm(
    RowData list,
    List<RowData> foods,
    List<RowData> tasks, [
    RowData? task,
  ]) async {
    final edit = task != null;
    final item = task ?? {};
    final used = tasks
        .where((t) => t['id'] != item['id'])
        .map((t) => t['foodName'])
        .toSet();
    final options = names(foods)..removeWhere(used.contains);
    if (options.isEmpty) {
      message(
        context,
        foods.isEmpty
            ? 'Thêm thực phẩm tại Tủ lạnh → Thực phẩm trước khi lập danh sách.'
            : 'Tất cả thực phẩm đã có trong danh sách này.',
      );
      return;
    }
    final changed = await editEntry(
      context,
      edit ? 'Sửa món cần mua' : 'Thêm món cần mua',
      [
        EntryField(
          'foodName',
          'Thực phẩm',
          type: FieldType.select,
          options: options,
          value: str(item, 'foodName'),
        ),
        EntryField(
          'quantity',
          'Số lượng',
          type: FieldType.number,
          value: edit ? amount(item['quantity']) : '1',
        ),
      ],
      (v) async {
        if (edit) {
          await api.put('shopping/task', {
            'taskId': item['id'],
            'newFoodName': v['foodName'],
            'newQuantity': v['quantity'],
          });
        } else {
          await api.post('shopping/task', {
            'listId': list['id'],
            'tasks': [v],
          });
        }
      },
    );
    if (changed) reload();
  }

  Future<void> removeItem(String label, String path, RowData body) async {
    if (await confirmDelete(context, label) && mounted) {
      await change(() => api.delete(path, body));
    }
  }

  Widget listCard(
    RowData list,
    List<RowData> tasks,
    List<RowData> foods,
    List<RowData> members,
    bool expanded,
  ) {
    final count = tasks.where((t) => t['purchased'] == true).length;
    final editable =
        leader || str(list, 'assignToUsername') == str(api.user, 'username');
    final lines = [
      shortDate(str(list, 'date')),
      str(list, 'assignToUsername'),
      '$count/${tasks.length} đã mua',
    ].where((s) => s.isNotEmpty);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        key: PageStorageKey('shopping-${list['id']}'),
        initiallyExpanded: expanded,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: const Icon(Icons.shopping_basket_outlined),
        title: Text(
          str(list, 'name'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(lines.join(' · ')),
        children: [
          if (str(list, 'note').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(str(list, 'note')),
              ),
            ),
          if (tasks.isEmpty)
            const ListTile(
              dense: true,
              title: Text('Danh sách này chưa có món cần mua.'),
            ),
          for (final t in tasks)
            ListTile(
              leading: Checkbox(
                value: t['purchased'] == true,
                onChanged: busy
                    ? null
                    : (v) => change(
                        () => api.put('shopping/task', {
                          'taskId': t['id'],
                          'purchased': v,
                        }),
                      ),
              ),
              title: Text(
                str(t, 'foodName'),
                style: TextStyle(
                  decoration: t['purchased'] == true
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              subtitle: Text('${amount(t['quantity'])} ${str(t, 'unitName')}'),
              trailing: RowMenu(
                edit: () => taskForm(list, foods, tasks, t),
                remove: () => removeItem(str(t, 'foodName'), 'shopping/task', {
                  'taskId': t['id'],
                }),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => taskForm(list, foods, tasks),
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm món'),
                ),
                const Spacer(),
                if (editable)
                  RowMenu(
                    edit: () => listForm(members, list),
                    remove: () => removeItem(
                      'Danh sách “${str(list, 'name')}” cùng các món cần mua.',
                      'shopping',
                      {'listId': list['id']},
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Đi chợ',
    children: [
      ready((bundle) {
        final [all, allTasks, foods, members] = bundle;
        final today = isoDay(DateTime.now());
        final lists =
            all
                .where(
                  (l) =>
                      filter == 'Tất cả' ||
                      (filter == 'Hôm nay'
                          ? l['date'] == today
                          : l['assignToUsername'] == api.user['username']),
                )
                .toList()
              ..sort((a, b) => str(b, 'date').compareTo(str(a, 'date')));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final f in ['Tất cả', 'Hôm nay', 'Được giao'])
                      ChoiceChip(
                        label: Text(f),
                        selected: filter == f,
                        onSelected: (_) => setState(() => filter = f),
                      ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: () => listForm(members),
                  icon: const Icon(Icons.add),
                  label: const Text('Tạo danh sách'),
                ),
              ],
            ),
            SectionTitle('Danh sách mua sắm', count: lists.length),
            if (lists.isEmpty)
              EmptyPanel(
                icon: Icons.shopping_basket_outlined,
                title: all.isEmpty
                    ? 'Chưa có danh sách mua sắm'
                    : 'Chưa có danh sách phù hợp',
                detail: all.isEmpty
                    ? 'Tạo danh sách và chọn người đi chợ cho gia đình.'
                    : null,
              ),
            for (final list in lists)
              listCard(
                list,
                allTasks.where((t) => t['listId'] == list['id']).toList(),
                foods,
                members,
                list == lists.first,
              ),
          ],
        );
      }),
    ],
  );
}
