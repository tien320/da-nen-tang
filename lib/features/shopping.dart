import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'photo.dart';
import 'quick_food.dart';
import 'food_picker.dart';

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
    if (task == null) {
      final changed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (_) => FoodPicker(
          api: api,
          listId: list['id'],
          foods: foods,
          usedNames: tasks.map((t) => str(t, 'foodName')).toSet(),
        ),
      );
      if (changed == true) reload();
      return;
    }
    final item = task;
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
      'Sửa món cần mua',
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
          value: amount(item['quantity']),
        ),
      ],
      (v) async {
        await api.put('shopping/task', {
          'taskId': item['id'],
          'newFoodName': v['foodName'],
          'newQuantity': v['quantity'],
        });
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
    final foodMap = {for (final f in foods) str(f, 'name'): f};
    final count = tasks.where((t) => t['purchased'] == true).length;
    final total = tasks.length;
    final progress = total == 0 ? 0.0 : count / total;
    final editable =
        leader ||
        list['creatorId'] == api.user['id'] ||
        str(list, 'assignToUsername') == str(api.user, 'username');
    final assignee = str(list, 'assignToUsername');
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        key: PageStorageKey('shopping-${list['id']}'),
        initiallyExpanded: expanded,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: total > 0 && count == total
                ? softGreen
                : const Color(0xfff3e5d8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            total > 0 && count == total
                ? Icons.check_circle_rounded
                : Icons.shopping_basket_rounded,
            color: total > 0 && count == total
                ? forest
                : const Color(0xff99613f),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                str(list, 'name'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: total > 0 && count == total ? forest : softGreen,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$count/$total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: total > 0 && count == total ? Colors.white : forest,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 13,
                    color: muted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    shortDate(str(list, 'date')),
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                  if (assignee.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    const Icon(Icons.person_outline, size: 14, color: muted),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        '@$assignee',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                  ],
                ],
              ),
              if (total > 0) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: const Color(0xffe9eee9),
                    color: forest,
                  ),
                ),
              ],
            ],
          ),
        ),
        children: [
          if (str(list, 'note').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  str(list, 'note'),
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            ),
          if (tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Text(
                'Chưa có món nào.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
          for (final t in tasks)
            Builder(
              builder: (context) {
                final food = foodMap[str(t, 'foodName')];
                final done = t['purchased'] == true;
                return ListTile(
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: done,
                        onChanged: busy || t['received'] == true
                            ? null
                            : (v) => change(
                                () => api.put('shopping/task', {
                                  'taskId': t['id'],
                                  'purchased': v,
                                }),
                              ),
                      ),
                      foodVisual(
                        image: food?['image'] as String?,
                        category: food?['foodCategoryName']?.toString() ?? '',
                        name: str(t, 'foodName'),
                        size: 40,
                      ),
                    ],
                  ),
                  title: Text(
                    str(t, 'foodName'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: done ? muted : ink,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Text(
                    '${amount(t['quantity'])} ${str(t, 'unitName')}',
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                  trailing: t['received'] == true
                      ? const Tooltip(
                          message: 'Đã nhập tủ lạnh',
                          child: Icon(Icons.inventory_2_outlined),
                        )
                      : RowMenu(
                          receive: done && t['received'] != true
                              ? () async {
                                  final saved = await editEntry(
                                    context,
                                    'Nhập vào tủ lạnh',
                                    [
                                      EntryField(
                                        'useWithin',
                                        'Hạn dùng',
                                        optional: true,
                                        suggest: (v) => suggestExpiry(
                                          context,
                                          api,
                                          foods,
                                          {...v, 'foodName': t['foodName']},
                                        ),
                                        type: FieldType.day,
                                        value: isoDay(
                                          DateTime.now().add(
                                            const Duration(days: 3),
                                          ),
                                        ),
                                      ),
                                      const EntryField(
                                        'location',
                                        'Vị trí',
                                        optional: true,
                                      ),
                                    ],
                                    (v) async {
                                      await api.post(
                                        'shopping/task/${t['id']}/stock',
                                        v,
                                      );
                                    },
                                  );
                                  if (saved && mounted) {
                                    message(
                                      this.context,
                                      'Đã nhập tủ. Nếu nhập thêm, tủ giữ hạn dùng sớm nhất.',
                                    );
                                    reload();
                                  }
                                }
                              : null,
                          edit: () => taskForm(list, foods, tasks, t),
                          remove: () => removeItem(
                            str(t, 'foodName'),
                            'shopping/task',
                            {'taskId': t['id']},
                          ),
                        ),
                );
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 10, 12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => taskForm(list, foods, tasks),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Thêm món'),
                ),
                const Spacer(),
                if (editable &&
                    tasks.any(
                      (t) => t['purchased'] == true && t['received'] != true,
                    ))
                  IconButton(
                    tooltip: 'Hoàn tất đi chợ',
                    icon: const Icon(Icons.inventory_2_outlined),
                    onPressed: () async {
                      final items = <Map<String, dynamic>>[];
                      for (final task in tasks.where(
                        (t) => t['purchased'] == true && t['received'] != true,
                      )) {
                        if (!mounted) return;
                        final ok = await editEntry(
                          context,
                          'Nhập ${task['foodName']}',
                          [
                            EntryField(
                              'useWithin',
                              'Hạn sử dụng',
                              optional: true,
                              suggest: (v) => suggestExpiry(
                                context,
                                api,
                                foods,
                                {...v, 'foodName': task['foodName']},
                              ),
                              type: FieldType.day,
                              value: isoDay(
                                DateTime.now().add(const Duration(days: 3)),
                              ),
                            ),
                            const EntryField(
                              'location',
                              'Vị trí bảo quản',
                              optional: true,
                            ),
                          ],
                          (v) async {
                            items.add({'taskId': task['id'], ...v});
                          },
                        );
                        if (!ok) return;
                      }
                      if (!mounted) return;
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Hoàn tất đi chợ?'),
                          content: Text(
                            'Nhập ${items.length} món đã mua vào tủ lạnh. Món chưa mua vẫn ở lại danh sách.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Hủy'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Nhập tủ'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await change(
                          () => api.post('shopping/${list['id']}/complete', {
                            'items': items,
                          }),
                        );
                      }
                    },
                  ),
                IconButton(
                  tooltip: 'Sao chép danh sách',
                  onPressed: () => change(
                    () => api.post('shopping/${list['id']}/copy', {
                      'date': isoDay(DateTime.now()),
                    }),
                  ),
                  icon: const Icon(Icons.copy_outlined),
                ),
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
    banner: const VisualBanner(
      asset: 'assets/banner_shopping.jpg',
      badge: 'Gia đình cùng đi chợ',
      title: 'Danh sách mua sắm',
    ),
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
                  spacing: 8,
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
            const SizedBox(height: 14),
            if (lists.isEmpty)
              EmptyPanel(
                icon: Icons.shopping_basket_rounded,
                imageAsset: 'assets/banner_shopping.jpg',
                title: all.isEmpty
                    ? 'Chưa có danh sách mua sắm'
                    : 'Không có danh sách phù hợp',
                action: FilledButton.icon(
                  onPressed: () => listForm(members),
                  icon: const Icon(Icons.add),
                  label: const Text('Tạo danh sách'),
                ),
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
