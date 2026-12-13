import 'package:flutter/material.dart';

import 'api.dart';
import 'design.dart';
import 'features/photo.dart';
import 'push.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.api,
    required this.push,
    required this.enablePush,
  });
  final Api api;
  final ExpiryPush push;
  final Future<void> Function() enablePush;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  List<dynamic> members = [];
  bool loading = true, working = false, pushOn = false;
  Object? error;
  Api get api => widget.api;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      await api.reloadUser();
      final rows = api.user['groupId'] == null
          ? []
          : await api.get('user/group') as List;
      final push = await widget.push.enabled();
      if (mounted) {
        setState(() {
          members = rows;
          pushOn = push;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> act(
    Future<void> Function() mutation, {
    String? message,
    bool reload = true,
  }) async {
    if (working) return;
    setState(() => working = true);
    try {
      await mutation();
      if (mounted && reload) await load();
      if (mounted && message != null) showMessage(context, message);
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> edit(
    String title,
    Map<String, String> fields,
    Future<void> Function(Map<String, String>) save, {
    bool passwords = false,
  }) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(
        title: title,
        fields: fields,
        save: save,
        passwords: passwords,
      ),
    );
    if (done == true && mounted) await load();
  }

  Future<bool> confirm(String title, String detail, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(detail),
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
      ) ??
      false;

  Future<void> remove(dynamic member) async {
    final self = member['id'] == api.user['id'];
    final text = self && members.length == 1
        ? 'Bạn là thành viên cuối cùng. Dữ liệu đi chợ, tủ lạnh và thực đơn của nhóm sẽ bị xóa.'
        : '${member['name']} sẽ mất quyền truy cập dữ liệu của nhóm.';
    if (await confirm(
          self ? 'Rời nhóm gia đình?' : 'Xóa thành viên?',
          text,
          self ? 'Rời nhóm' : 'Xóa',
        ) &&
        mounted) {
      await act(() async {
        await api.delete('user/group', {'username': member['username']});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = api.user;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          VisualBanner(
            asset: 'assets/market.jpg',
            badge: u['isLeader'] == true ? 'Trưởng nhóm' : 'Thành viên',
            title: u['name'] ?? 'Tài khoản',
            height: 132,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 16,
              ),
              leading:
                  photoThumbnail(u['image'] as String?, size: 54) ??
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: softGreen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: forest,
                      size: 28,
                    ),
                  ),
              title: Text(
                u['name'] ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              subtitle: Text(
                "@${u['username']} · ${u['email']}",
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nhóm gia đình',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
              if (u['isLeader'] == true)
                OutlinedButton.icon(
                  onPressed: working
                      ? null
                      : () => edit('Thêm thành viên', {'Tên đăng nhập': ''}, (
                          v,
                        ) async {
                          await api.post('user/group/add', {
                            'username': v['Tên đăng nhập'],
                          });
                        }),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt, size: 17),
                  label: const Text('Thêm'),
                ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Cập nhật nhóm',
                icon: const Icon(Icons.refresh),
                onPressed: working ? null : load,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loading) const LinearProgressIndicator(),
          if (error != null) ErrorNotice(error!, retry: load),
          if (u['groupId'] == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tạo nhóm hoặc nhờ trưởng nhóm thêm @${u['username']}.',
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      icon: const Icon(Icons.group_add_outlined),
                      label: const Text('Tạo nhóm gia đình'),
                      onPressed: working
                          ? null
                          : () => act(() async {
                              await api.post('user/group');
                            }),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final (idx, m) in members.indexed) ...[
                    if (idx > 0) const Divider(height: 1),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: m['isLeader'] == true
                            ? softGreen
                            : const Color(0xfff3e5d8),
                        child: Icon(
                          Icons.person_rounded,
                          color: m['isLeader'] == true
                              ? forest
                              : const Color(0xff99613f),
                        ),
                      ),
                      title: Text(
                        m['name'],
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        "@${m['username']} · ${m['isLeader'] == true ? 'Trưởng nhóm' : 'Thành viên'}",
                        style: const TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: u['isLeader'] == true || m['id'] == u['id']
                          ? IconButton(
                              tooltip: m['id'] == u['id']
                                  ? 'Rời nhóm'
                                  : 'Xóa khỏi nhóm',
                              icon: Icon(
                                m['id'] == u['id']
                                    ? Icons.logout
                                    : Icons.person_remove_outlined,
                              ),
                              onPressed: working ? null : () => remove(m),
                            )
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.manage_accounts_outlined,
                    color: forest,
                  ),
                  title: const Text('Sửa hồ sơ'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => edit(
                    'Sửa hồ sơ',
                    {'Họ và tên': u['name'], 'Tên đăng nhập': u['username']},
                    (v) async {
                      await api.put('user', {
                        'name': v['Họ và tên'],
                        'username': v['Tên đăng nhập'],
                      });
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.add_a_photo_outlined,
                    color: forest,
                  ),
                  title: const Text('Đổi ảnh đại diện'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: working
                      ? null
                      : () => act(() async {
                          final photo = await pickPhoto();
                          if (photo != null) {
                            await api.put('user', {'image': photo});
                          }
                        }),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.key_outlined, color: forest),
                  title: const Text('Đổi mật khẩu'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => edit(
                    'Đổi mật khẩu',
                    {'Mật khẩu hiện tại': '', 'Mật khẩu mới': ''},
                    (v) async {
                      await api.post('user/change-password', {
                        'oldPassword': v['Mật khẩu hiện tại'],
                        'newPassword': v['Mật khẩu mới'],
                      });
                    },
                    passwords: true,
                  ),
                ),
                if (ExpiryPush.supported) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(
                      Icons.notifications_outlined,
                      color: forest,
                    ),
                    title: const Text('Nhắc thực phẩm sắp hết hạn'),
                    subtitle: Text(
                      pushOn
                          ? 'Thiết bị đã đăng ký nhận nhắc hạn'
                          : 'Chưa đăng ký trên thiết bị này',
                    ),
                    value: pushOn,
                    onChanged: working
                        ? null
                        : (v) =>
                              act(v ? widget.enablePush : widget.push.disable),
                  ),
                  TextButton.icon(
                    onPressed: working
                        ? null
                        : () => act(widget.push.openSettings),
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Mở cài đặt thông báo'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: working
                      ? null
                      : () => act(() async {
                          await widget.push.disable();
                          await api.logout();
                        }, reload: false),
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: coralRed,
                  side: const BorderSide(color: coralRed, width: 1.5),
                ),
                onPressed: working
                    ? null
                    : () async {
                        if (await confirm(
                              'Xóa tài khoản?',
                              'Tài khoản sẽ bị xóa vĩnh viễn. Nếu bạn là thành viên cuối cùng, dữ liệu của nhóm cũng sẽ bị xóa.',
                              'Xóa tài khoản',
                            ) &&
                            mounted) {
                          await act(() async {
                            await api.delete('user');
                            await api.clear();
                          }, reload: false);
                        }
                      },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Xóa tài khoản'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    required this.fields,
    required this.save,
    required this.passwords,
  });
  final String title;
  final Map<String, String> fields;
  final Future<void> Function(Map<String, String>) save;
  final bool passwords;
  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final inputs = widget.fields.map(
    (k, v) => MapEntry(k, TextEditingController(text: v)),
  );
  bool busy = false;
  Object? error;
  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(
        inputs.map(
          (k, v) => MapEntry(k, widget.passwords ? v.text : v.text.trim()),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in inputs.entries)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: field.value,
                  obscureText: widget.passwords,
                  enabled: !busy,
                  decoration: InputDecoration(labelText: field.key),
                ),
              ),
            if (error != null) ErrorNotice(error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(onPressed: busy ? null : save, child: const Text('Lưu')),
      ],
    ),
  );
}
