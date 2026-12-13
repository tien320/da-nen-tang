import 'package:flutter/material.dart';

import 'api.dart';
import 'design.dart';
import 'features/common.dart';

DateTime? parseAuditTime(String value) {
  final rawTime = value.replaceFirst(' ', 'T');
  final zoned = RegExp(r'(Z|[+-]\d{2}(?::?\d{2})?)$').hasMatch(rawTime);
  return DateTime.tryParse(zoned ? rawTime : '${rawTime}Z')?.toLocal();
}

enum _Area {
  users('Tài khoản', 'users', Icons.people_alt_outlined),
  categories('Loại thực phẩm', 'category', Icons.category_outlined),
  units('Đơn vị đo', 'unit', Icons.straighten_outlined),
  foods('Thực phẩm gia đình', 'food', Icons.kitchen_outlined),
  settings('Cấu hình', 'settings', Icons.settings_outlined),
  logs('Nhật ký', 'logs', Icons.history);

  const _Area(this.label, this.path, this.icon);
  final String label, path;
  final IconData icon;
  bool get isCatalog => this == categories || this == units;
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.api});
  final Api api;
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends LoadedPage<AdminPage, List<RowData>> {
  _Area area = _Area.users;
  String filter = '';
  String? familyId;
  List<RowData> families = [];

  @override
  Future<List<RowData>> fetch() async {
    if (area == _Area.foods) {
      families = rows(await widget.api.get('admin/families'));
      if (!families.any((f) => '${f['id']}' == familyId)) {
        familyId = families.isEmpty ? null : '${families.first['id']}';
      }
      if (familyId == null) return [];
      return rows(await widget.api.get('admin/food', {'groupId': familyId!}));
    }
    return rows(await widget.api.get('admin/${area.path}'));
  }

  Future<void> editFood([RowData? item]) async {
    final groupId = familyId;
    if (groupId == null) return;
    try {
      final categories = names(rows(await widget.api.get('food/category')));
      final units = names(rows(await widget.api.get('food/unit')));
      if (!mounted) return;
      final saved = await editEntry(
        context,
        item == null ? 'Thêm thực phẩm' : 'Sửa thực phẩm',
        [
          EntryField(
            'name',
            'Tên thực phẩm',
            value: item == null ? '' : str(item, 'name'),
          ),
          EntryField(
            'category',
            'Loại thực phẩm',
            type: FieldType.select,
            options: categories,
            value: item == null ? '' : str(item, 'foodCategoryName'),
          ),
          EntryField(
            'unit',
            'Đơn vị',
            type: FieldType.select,
            options: units,
            value: item == null ? '' : str(item, 'unitName'),
          ),
        ],
        (v) async {
          if (item == null) {
            await widget.api.post('admin/food', {
              'groupId': groupId,
              'name': v['name'],
              'foodCategoryName': v['category'],
              'unitName': v['unit'],
            });
          } else {
            await widget.api.put('admin/food', {
              'groupId': groupId,
              'name': item['name'],
              'newName': v['name'],
              'newCategory': v['category'],
              'newUnit': v['unit'],
            });
          }
        },
      );
      if (saved) reload();
    } catch (e) {
      if (mounted) message(context, e.toString());
    }
  }

  Future<void> deleteFood(RowData item) async {
    if (!await confirmDelete(context, str(item, 'name')) || !mounted) return;
    await change(
      () => widget.api.delete('admin/food', {
        'groupId': familyId,
        'name': item['name'],
      }),
    );
  }

  Future<void> storageRule() async {
    final categories = rows(await widget.api.get('food/category'));
    if (!mounted) return;
    await editEntry(
      context,
      'Gợi ý hạn bảo quản',
      [
        EntryField(
          'category',
          'Danh mục',
          type: FieldType.select,
          options: names(categories),
        ),
        const EntryField(
          'location',
          'Vị trí',
          type: FieldType.select,
          options: ['Ngăn mát', 'Ngăn đông', 'Nhiệt độ phòng'],
        ),
        const EntryField(
          'days',
          'Số ngày gợi ý',
          type: FieldType.number,
          value: '3',
        ),
      ],
      (v) async => widget.api.put('admin/storage-rules', {
        'categoryId': categories.firstWhere(
          (c) => c['name'] == v['category'],
        )['id'],
        'location': v['location'],
        'days': int.tryParse(v['days']) ?? -1,
      }),
    );
  }

  Future<void> editSetting(RowData item) async {
    final saved = await editEntry(
      context,
      'Nhắc trước hạn dùng',
      [EntryField('value', 'Số ngày (0–30)', value: str(item, 'value'))],
      (v) => widget.api.put('admin/settings', {
        'name': item['name'],
        'value': v['value'],
      }),
    );
    if (saved) reload();
  }

  void selectArea(_Area next) {
    if (area == next) return;
    area = next;
    filter = '';
    reload();
  }

  Future<void> setAccountActive(RowData user) async {
    final active = user['active'] != true;
    final action = active ? 'Mở khóa' : 'Khóa';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action tài khoản?'),
        content: Text(
          active
              ? '${user['name']} sẽ có thể đăng nhập lại.'
              : '${user['name']} sẽ được đăng xuất khỏi các thiết bị.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await change(
      () => widget.api.put('admin/users', {'id': user['id'], 'active': active}),
    );
  }

  Future<void> editCatalog([RowData? item]) async {
    final current = area;
    final label = current.label.toLowerCase();
    final added = item == null;
    final saved = await editEntry(
      context,
      '${added ? 'Thêm' : 'Đổi tên'} $label',
      [EntryField('name', 'Tên $label', value: item?['name'] as String? ?? '')],
      (values) async {
        final name = values['name'];
        final url = 'admin/${current.path}';
        if (added) {
          await widget.api.post(url, {
            current == _Area.units ? 'unitName' : 'name': name,
          });
        } else {
          await widget.api.put(url, {'oldName': item['name'], 'newName': name});
        }
      },
    );
    if (saved) reload();
  }

  Future<void> deleteCatalog(RowData item) async {
    final current = area;
    if (!await confirmDelete(context, str(item, 'name')) || !mounted) return;
    await change(
      () => widget.api.delete('admin/${current.path}', {
        current == _Area.units ? 'unitName' : 'name': item['name'],
      }),
    );
  }

  Widget accountTile(RowData user) {
    final active = user['active'] == true;
    final own = user['id'] == widget.api.user['id'];
    final admin = user['role'] == 'admin';
    final verified = user['verified'] == true;
    final status = !active
        ? 'Đã khóa'
        : verified
        ? 'Đã xác minh'
        : 'Chờ xác minh';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      leading: CircleAvatar(
        backgroundColor: active
            ? const Color(0xffdcecdf)
            : const Color(0xffecebe6),
        foregroundColor: active ? forest : muted,
        child: Icon(
          admin ? Icons.admin_panel_settings_outlined : Icons.person_outline,
        ),
      ),
      title: Text('${user['name']}${own ? ' (bạn)' : ''}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(str(user, 'email')),
          Text(
            '${admin ? 'Quản trị viên' : '@${user['username']}'} · $status',
            style: TextStyle(
              color: active ? muted : Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
      trailing: own
          ? null
          : IconButton(
              tooltip: active ? 'Khóa tài khoản' : 'Mở khóa tài khoản',
              onPressed: busy ? null : () => setAccountActive(user),
              icon: Icon(
                active ? Icons.lock_outline : Icons.lock_open_outlined,
              ),
            ),
    );
  }

  Widget logTile(RowData row) {
    final time = parseAuditTime(str(row, 'time'));
    final hhmm = time == null
        ? ''
        : '${shortDate(isoDay(time))} lúc ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final method = str(row, 'method');
    final action =
        {
          'POST': 'Tạo hoặc thực hiện',
          'PUT': 'Cập nhật',
          'DELETE': 'Xóa',
        }[method] ??
        method;
    final user = row['username'] as String?;
    return ListTile(
      leading: const Icon(Icons.history, color: muted),
      title: Text('$action · /${row['path']}'),
      subtitle: Text('${user != null ? '@$user' : 'Tài khoản đã xóa'} · $hhmm'),
    );
  }

  Widget results(List<RowData> data) {
    final shown = area == _Area.users && filter.isNotEmpty
        ? data
              .where(
                (row) => [
                  'name',
                  'username',
                  'email',
                ].any((k) => str(row, k).toLowerCase().contains(filter)),
              )
              .toList()
        : data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (area == _Area.foods) ...[
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 260,
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: familyId,
                  hint: const Text('Chọn gia đình'),
                  items: families
                      .map(
                        (f) => DropdownMenuItem(
                          value: '${f['id']}',
                          child: Text(
                            'Nhóm ${f['id']} · ${f['leaderName'] ?? 'Chưa có trưởng nhóm'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (v) {
                          familyId = v;
                          reload();
                        },
                ),
              ),
              FilledButton.icon(
                onPressed: familyId == null || busy ? null : () => editFood(),
                icon: const Icon(Icons.add),
                label: const Text('Thêm thực phẩm'),
              ),
            ],
          ),
        ],
        SectionTitle(
          area == _Area.logs ? 'Thao tác gần đây' : area.label,
          count: shown.length,
        ),
        if (shown.isEmpty)
          EmptyPanel(
            icon: area.icon,
            title: area == _Area.users && filter.isNotEmpty
                ? 'Không tìm thấy tài khoản phù hợp'
                : 'Chưa có ${area.label.toLowerCase()}',
          )
        else
          Card(
            child: Column(
              children: [
                for (final (i, row) in shown.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  if (area == _Area.users)
                    accountTile(row)
                  else if (area == _Area.logs)
                    logTile(row)
                  else if (area == _Area.foods)
                    ListTile(
                      title: Text(str(row, 'name')),
                      subtitle: Text(
                        '${row['foodCategoryName']} · ${row['unitName']}',
                      ),
                      trailing: RowMenu(
                        edit: () => editFood(row),
                        remove: () => deleteFood(row),
                      ),
                    )
                  else if (area == _Area.settings)
                    ListTile(
                      title: const Text('Nhắc trước hạn dùng'),
                      subtitle: Text(
                        '${row['value']} ngày · áp dụng cho danh sách nhắc hạn và push',
                      ),
                      trailing: IconButton(
                        onPressed: () => editSetting(row),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    )
                  else
                    ListTile(
                      leading: Icon(area.icon, color: forest),
                      title: Text(str(row, 'name')),
                      trailing: RowMenu(
                        edit: () => editCatalog(row),
                        remove: () => deleteCatalog(row),
                      ),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Quản trị hệ thống',
    action: IconButton(
      tooltip: 'Làm mới',
      onPressed: busy ? null : reload,
      icon: const Icon(Icons.refresh),
    ),
    children: [
      TextButton.icon(
        onPressed: storageRule,
        icon: const Icon(Icons.inventory_2_outlined),
        label: const Text('Gợi ý hạn bảo quản'),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final tab in _Area.values)
            ChoiceChip(
              avatar: Icon(tab.icon, size: 18),
              label: Text(tab.label),
              showCheckmark: false,
              selected: area == tab,
              onSelected: busy ? null : (_) => selectArea(tab),
            ),
        ],
      ),
      const SizedBox(height: 16),
      if (area == _Area.users)
        SearchBox(
          'Tìm tên, email hoặc tên đăng nhập',
          (value) => setState(() => filter = value.trim().toLowerCase()),
        ),
      if (area.isCatalog)
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: busy ? null : () => editCatalog(),
            icon: const Icon(Icons.add),
            label: Text('Thêm ${area.label.toLowerCase()}'),
          ),
        ),
      ready(results),
    ],
  );
}
