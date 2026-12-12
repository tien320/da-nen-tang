import 'package:flutter/material.dart';

import 'api.dart';
import 'design.dart';
import 'features/common.dart';

enum _Area {
  users('Tài khoản', 'users', Icons.people_alt_outlined),
  categories('Loại thực phẩm', 'category', Icons.category_outlined),
  units('Đơn vị đo', 'unit', Icons.straighten_outlined),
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

  @override
  Future<List<RowData>> fetch() async =>
      rows(await widget.api.get('admin/${area.path}'));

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
    final time = DateTime.tryParse(
      '${str(row, 'time').replaceFirst(' ', 'T')}Z',
    )?.toLocal();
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
