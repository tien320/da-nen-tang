import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_components.dart';
import '../auth/state/auth_provider.dart';
import '../grocery/data/grocery_models.dart';
import '../grocery/state/grocery_provider.dart';

class MoreMenuScreen extends StatelessWidget {
  const MoreMenuScreen({super.key});

  static const _entries = [
    (
      'Thực phẩm',
      Icons.inventory_2_outlined,
      'Danh sách, tìm kiếm và quản lý thực phẩm'
    ),
    (
      'Gợi ý món',
      Icons.auto_awesome_outlined,
      'Xem món phù hợp với nguyên liệu đang có'
    ),
    (
      'Thống kê',
      Icons.bar_chart_rounded,
      'Theo dõi mua sắm và sử dụng thực phẩm'
    ),
    (
      'Nhóm gia đình',
      Icons.groups_2_outlined,
      'Thành viên và quyền trong nhóm'
    ),
    ('Tài khoản', Icons.account_circle_outlined, 'Hồ sơ và cài đặt tài khoản'),
    (
      'Quản trị',
      Icons.admin_panel_settings_outlined,
      'Người dùng, danh mục, đơn vị và nhật ký'
    ),
    (
      'Trạng thái giao diện',
      Icons.view_quilt_outlined,
      'Xem mẫu tải, rỗng, lỗi và chưa vào nhóm'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final entries = _entries
        .where((entry) => entry.$1 != 'Quản trị' || auth.isSystemAdmin)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Thêm tính năng',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        const Text('Chọn một mục để mở màn hình.',
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 18),
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SurfaceCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(entry.$2, color: AppColors.green),
                title: Text(entry.$1,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(entry.$3),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ChecklistFeatureScreen(title: entry.$1),
                )),
              ),
            ),
          ),
      ],
    );
  }
}

class ChecklistFeatureScreen extends StatefulWidget {
  const ChecklistFeatureScreen({required this.title, super.key});
  final String title;

  @override
  State<ChecklistFeatureScreen> createState() => _ChecklistFeatureScreenState();
}

class NotificationInboxScreen extends StatelessWidget {
  const NotificationInboxScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Thông báo')),
        body: Consumer<GroceryProvider>(
          builder: (context, grocery, _) {
            final expiring = grocery.fridgeItems
                .where((item) => item.expiresSoon || item.isExpired)
                .toList()
              ..sort((a, b) => (a.expiryDate ?? DateTime(9999))
                  .compareTo(b.expiryDate ?? DateTime(9999)));
            final item = expiring.isEmpty ? null : expiring.first;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.notification_important_outlined),
                    ),
                    title: Text('${item?.name ?? 'Thực phẩm'} sắp hết hạn'),
                    subtitle: Text(item?.expiryDate == null
                        ? 'Chạm để xem trong tủ lạnh'
                        : 'Hạn ${_dateLabel(item!.expiryDate!)} · Chạm để xem trong tủ lạnh'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => NotifiedFridgeItemScreen(item: item),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class NotifiedFridgeItemScreen extends StatelessWidget {
  const NotifiedFridgeItemScreen({this.item, super.key});

  final FridgeItem? item;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết thực phẩm')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const CircleAvatar(
                radius: 34, child: Icon(Icons.local_drink_outlined, size: 32)),
            const SizedBox(height: 12),
            Text(item?.name ?? 'Thực phẩm',
                style: Theme.of(context).textTheme.headlineSmall),
            ListTile(
                title: const Text('Số lượng'),
                trailing: Text('${item?.quantity ?? '1'} ${item?.unit ?? ''}')),
            ListTile(
                title: const Text('Hạn sử dụng'),
                trailing: Text(item?.expiryDate == null
                    ? 'Còn 2 ngày'
                    : _dateLabel(item!.expiryDate!))),
            ListTile(
                title: const Text('Vị trí'),
                trailing: Text(item?.location ?? 'Tủ lạnh')),
          ],
        ),
      );
}

class _ChecklistFeatureScreenState extends State<ChecklistFeatureScreen> {
  final _search = TextEditingController();
  final List<(String, String, String)> _foodItems = [
    ('Cà chua', 'Rau củ', 'kg'),
    ('Sữa tươi', 'Đồ khô', 'hộp'),
    ('Rau cải', 'Rau củ', 'bó'),
    ('Cá hồi', 'Thịt cá', 'kg'),
  ];
  final Set<String> _lockedUsers = {};
  final Set<String> _removedGroupMembers = {};
  final List<String> _localGroupMembers = [];
  final Map<String, List<String>> _adminEntries = {
    'Danh mục': ['Rau củ'],
    'Đơn vị': ['kg', 'hộp'],
  };
  String _filter = 'Tất cả';
  DateTime? _startDate;
  DateTime? _endDate;
  String _statsRange = 'Tuần';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: _content(context),
        ),
        bottomNavigationBar: widget.title == 'Quản trị'
            ? NavigationBar(
                selectedIndex: const [
                  'Người dùng',
                  'Danh mục',
                  'Đơn vị',
                  'Nhật ký'
                ].indexOf(_filter).clamp(0, 3).toInt(),
                onDestinationSelected: (index) => setState(() => _filter =
                        const [
                      'Người dùng',
                      'Danh mục',
                      'Đơn vị',
                      'Nhật ký'
                    ][index]),
                destinations: const [
                  NavigationDestination(
                      icon: Icon(Icons.people_outline), label: 'Người dùng'),
                  NavigationDestination(
                      icon: Icon(Icons.category_outlined), label: 'Danh mục'),
                  NavigationDestination(
                      icon: Icon(Icons.straighten), label: 'Đơn vị'),
                  NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      label: 'Nhật ký'),
                ],
              )
            : null,
      );

  List<Widget> _content(BuildContext context) => switch (widget.title) {
        'Thực phẩm' => _foods(context),
        'Gợi ý món' => _suggestions(context),
        'Thống kê' => _statistics(context),
        'Nhóm gia đình' => _group(context),
        'Tài khoản' => _account(context),
        'Quản trị' => _admin(context),
        'Trạng thái giao diện' => _states(context),
        _ => [const Text('Chưa có nội dung')],
      };

  List<Widget> _foods(BuildContext context) {
    final canManage = context.watch<AuthProvider>().isGroupLeader;
    final query = _search.text.trim().toLowerCase();
    final visibleFoods = _foodItems.where((food) {
      return food.$1.toLowerCase().contains(query) &&
          (_filter == 'Tất cả' || food.$2 == _filter);
    });
    return [
      _searchBox('Tìm thực phẩm'),
      const SizedBox(height: 12),
      _chips(['Tất cả', 'Rau củ', 'Thịt cá', 'Đồ khô']),
      const SizedBox(height: 14),
      if (canManage)
        _action(context, '＋  Thêm thực phẩm', () => _editFood(context)),
      for (final food in visibleFoods)
        _row(food.$1, '${food.$2} · ${food.$3}',
            leading: const CircleAvatar(child: Icon(Icons.image_outlined)),
            onEdit: canManage ? () => _editFood(context, existing: food) : null,
            onDelete: canManage
                ? () => _confirmWithAction(context, 'Xóa ${food.$1}?', () {
                      setState(() => _foodItems.remove(food));
                    })
                : null),
      if (!visibleFoods.isNotEmpty)
        const SurfaceCard(child: Text('Không tìm thấy thực phẩm.')),
    ];
  }

  Future<void> _editFood(BuildContext context,
      {(String, String, String)? existing}) async {
    final name = TextEditingController(text: existing?.$1 ?? '');
    var category = existing?.$2 ?? 'Rau củ';
    var unit = existing?.$3 ?? 'kg';
    const categories = ['Rau củ', 'Thịt cá', 'Đồ khô', 'Gia vị', 'Khác'];
    const units = ['kg', 'g', 'l', 'ml', 'hộp', 'bó', 'cái'];
    final result = await showModalBottomSheet<(String, String, String)>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 22, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(existing == null ? 'Thêm thực phẩm' : 'Sửa thực phẩm',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  Container(
                    height: 110,
                    decoration: BoxDecoration(
                      color: AppColors.greenLight,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.image_outlined,
                        size: 42, color: AppColors.green),
                  ),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _toast(context, 'Mở chụp ảnh'),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Chụp ảnh'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _toast(context, 'Chọn ảnh'),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Chọn ảnh'),
                      ),
                    ),
                  ]),
                  TextField(
                      controller: name,
                      decoration:
                          const InputDecoration(labelText: 'Tên thực phẩm')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Danh mục'),
                    items: categories
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => category = value ?? category),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: units.contains(unit) ? unit : units.first,
                    decoration: const InputDecoration(labelText: 'Đơn vị gốc'),
                    items: units
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => unit = value ?? unit),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      final trimmedName = name.text.trim();
                      if (trimmedName.isEmpty) return;
                      Navigator.pop(
                          sheetContext, (trimmedName, category, unit));
                    },
                    child: const Text('Lưu'),
                  ),
                ]),
          ),
        ),
      ),
    );
    name.dispose();
    if (result == null || !mounted) return;
    setState(() {
      if (existing == null) {
        _foodItems.add(result);
      } else {
        final index = _foodItems.indexOf(existing);
        if (index >= 0) _foodItems[index] = result;
      }
    });
  }

  List<Widget> _suggestions(BuildContext context) => [
        const Text('Món phù hợp với nguyên liệu trong tủ',
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        for (final name in ['Canh rau củ', 'Trứng cà chua', 'Mì xào'])
          SurfaceCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 9),
                const LinearProgressIndicator(value: .75),
                const SizedBox(height: 5),
                const Text('Có 3/4 nguyên liệu · Thiếu: hành lá'),
                Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                        onPressed: () => _scheduleSuggestion(context, name),
                        child: const Text('Thêm vào lịch'))),
              ])),
      ];

  Future<void> _scheduleSuggestion(
      BuildContext context, String recipeName) async {
    var mealType = 'Bữa tối';
    var date = DateTime.now();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Thêm $recipeName vào lịch'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: mealType,
              decoration: const InputDecoration(labelText: 'Buổi'),
              items: const ['Bữa sáng', 'Bữa trưa', 'Bữa tối']
                  .map((value) =>
                      DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
              onChanged: (value) =>
                  setDialogState(() => mealType = value ?? mealType),
            ),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) setDialogState(() => date = picked);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text('Ngày: ${_dateLabel(date)}'),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy')),
            FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _toast(context,
                      'Đã thêm $recipeName vào ${mealType.toLowerCase()} ngày ${_dateLabel(date)}');
                },
                child: const Text('Lưu')),
          ],
        ),
      ),
    );
  }

  List<Widget> _statistics(BuildContext context) {
    final chartLabels = _statsRange == 'Tháng'
        ? ['1-7', '8-14', '15-21', '22-28', '29+']
        : ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final chartValues = _statsRange == 'Tháng'
        ? [.5, .75, .4, .9, .35]
        : [.35, .7, .5, .9, .45, .65, .3];
    return [
      Wrap(spacing: 8, children: [
        for (final range in ['Tuần', 'Tháng', 'Tùy chọn'])
          ChoiceChip(
            label: Text(range),
            selected: _statsRange == range,
            onSelected: (_) => setState(() => _statsRange = range),
          ),
      ]),
      if (_statsRange == 'Tùy chọn')
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _startDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) setState(() => _startDate = date);
                  },
                  child: Text(_startDate == null
                      ? 'Từ ngày'
                      : _dateLabel(_startDate!)))),
          const SizedBox(width: 8),
          Expanded(
              child: OutlinedButton(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _endDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) setState(() => _endDate = date);
                  },
                  child: Text(
                      _endDate == null ? 'Đến ngày' : _dateLabel(_endDate!)))),
        ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _metric('Đã mua', '18 món')),
        const SizedBox(width: 10),
        Expanded(child: _metric('Đã dùng', '12 món')),
      ]),
      const SizedBox(height: 14),
      SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_statsRange == 'Tháng'
                ? 'Mua và sử dụng theo tuần'
                : 'Mua và sử dụng theo ngày'),
            const SizedBox(height: 12),
            SizedBox(
              height: 174,
              child: Column(children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final value in chartValues)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Container(
                              height: 130 * value,
                              decoration: BoxDecoration(
                                color: AppColors.green,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  for (final label in chartLabels)
                    Expanded(
                        child: Text(label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.muted))),
                ]),
              ]),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _heading('Hay mua nhất'),
      _row('Rau cải', '6 lần'),
      _row('Trứng gà', '4 lần'),
      _heading('Hay dùng nhất'),
      _row('Cà chua', '5 lần'),
      _row('Thịt heo', '3 lần'),
    ];
  }

  List<Widget> _group(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.hasGroup) {
      final username = _username(auth);
      return [
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Bạn chưa vào nhóm gia đình.'),
              const SizedBox(height: 8),
              Text('Username của bạn: $username'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () =>
                    _form(context, 'Tạo nhóm gia đình', ['Tên nhóm']),
                child: const Text('Tạo nhóm'),
              ),
            ],
          ),
        ),
      ];
    }

    final isLeader = auth.isGroupLeader;
    final rawMembers = auth.group['members'];
    final members = rawMembers is List
        ? rawMembers.whereType<Map>().map((member) {
            final data = Map<String, dynamic>.from(member);
            final key = (data['username'] ??
                    data['email'] ??
                    data['id'] ??
                    data['name'] ??
                    '')
                .toString();
            final name = (data['fullName'] ??
                    data['name'] ??
                    data['username'] ??
                    data['email'] ??
                    key)
                .toString();
            final role = (data['role'] ?? '').toString().toLowerCase();
            return (key, name, role == 'leader' ? 'Trưởng nhóm' : 'Thành viên');
          }).where((member) =>
            member.$1.isNotEmpty && !_removedGroupMembers.contains(member.$1))
        : const <(String, String, String)>[];
    final otherMembers = members.where((member) =>
        member.$1 !=
            (auth.user['username'] ?? auth.user['email'] ?? '').toString() &&
        member.$2 != auth.displayName);
    return [
      SurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((auth.group['name'] ?? 'Nhóm gia đình').toString(),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
              '${otherMembers.length + _localGroupMembers.length + 1} thành viên'),
        ]),
      ),
      const SizedBox(height: 14),
      _row(auth.displayName, isLeader ? 'Trưởng nhóm' : 'Thành viên'),
      for (final member in otherMembers)
        _row(member.$2, member.$3,
            onDelete: isLeader
                ? () => _confirmWithAction(
                        context, 'Xóa ${member.$2} khỏi nhóm?', () {
                      setState(() => _removedGroupMembers.add(member.$1));
                    })
                : null),
      for (final username in _localGroupMembers)
        _row(username, 'Thành viên',
            onDelete: isLeader
                ? () =>
                    _confirmWithAction(context, 'Xóa $username khỏi nhóm?', () {
                      setState(() => _localGroupMembers.remove(username));
                    })
                : null),
      if (isLeader) ...[
        if (otherMembers.isEmpty && _localGroupMembers.isEmpty)
          const SurfaceCard(child: Text('Chưa có thành viên khác trong nhóm.')),
        const SizedBox(height: 16),
        const Text('Thêm thành viên theo username'),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.person_add_alt_1),
          ),
        ),
        const SizedBox(height: 8),
        _action(context, 'Thêm thành viên', () {
          final username = _search.text.trim();
          if (username.isEmpty) {
            _toast(context, 'Nhập username thành viên');
            return;
          }
          setState(() {
            if (!_localGroupMembers.contains(username)) {
              _localGroupMembers.add(username);
            }
            _search.clear();
          });
        }),
      ],
    ];
  }

  List<Widget> _account(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return [
      CircleAvatar(
          radius: 38,
          child: Text(auth.displayName.substring(0, 1).toUpperCase(),
              style: const TextStyle(fontSize: 26))),
      const SizedBox(height: 12),
      _row(auth.displayName, (auth.user['email'] ?? '').toString(),
          onEdit: () =>
              _form(context, 'Sửa hồ sơ', ['Tên', 'Email', 'Ảnh đại diện'])),
      _heading('Bảo mật'),
      _action(
          context,
          'Đổi mật khẩu',
          () =>
              _form(context, 'Đổi mật khẩu', ['Mật khẩu cũ', 'Mật khẩu mới'])),
      const SizedBox(height: 8),
      _action(context, 'Đăng xuất', () => _logout(context)),
      const SizedBox(height: 8),
      OutlinedButton(
          onPressed: () => _confirm(context, 'Xóa tài khoản vĩnh viễn?'),
          child: const Text('Xóa tài khoản')),
    ];
  }

  List<Widget> _admin(BuildContext context) {
    if (!context.watch<AuthProvider>().isSystemAdmin) {
      return [
        const SurfaceCard(
            child: Text('Chức năng này chỉ dành cho quản trị viên.'))
      ];
    }
    return [
      if (_filter == 'Người dùng' || _filter == 'Tất cả') ...[
        for (final email in ['an@example.com', 'binh@example.com'])
          _row(
            email,
            _lockedUsers.contains(email) ? 'Đã khóa' : 'Đang hoạt động',
            onEdit: () => setState(() {
              if (!_lockedUsers.add(email)) _lockedUsers.remove(email);
            }),
            editIcon: _lockedUsers.contains(email)
                ? Icons.lock_open_outlined
                : Icons.lock_outline_rounded,
            editTooltip: _lockedUsers.contains(email) ? 'Mở khóa' : 'Khóa',
          ),
      ] else if (_filter == 'Danh mục' || _filter == 'Đơn vị') ...[
        _action(context, '＋  Thêm ${_filter.toLowerCase()}', () async {
          final value =
              await _askText(context, 'Thêm ${_filter.toLowerCase()}');
          if (value != null && value.trim().isNotEmpty) {
            setState(() => _adminEntries[_filter]!.add(value.trim()));
          }
        }),
        for (final value in _adminEntries[_filter]!)
          _row(value, 'Đang sử dụng', onEdit: () async {
            final edited = await _askText(
                context, 'Sửa ${_filter.toLowerCase()}',
                initial: value);
            if (edited != null && edited.trim().isNotEmpty) {
              setState(() {
                final values = _adminEntries[_filter]!;
                final index = values.indexOf(value);
                if (index >= 0) values[index] = edited.trim();
              });
            }
          }, onDelete: () async {
            await _confirmWithAction(context, 'Xóa mục này?',
                () => setState(() => _adminEntries[_filter]!.remove(value)));
          }),
      ] else ...[
        _row('Đăng nhập', 'Nguyễn An · Hôm nay'),
        _row('Thêm thực phẩm', 'Trần Bình · Hôm nay')
      ],
    ];
  }

  List<Widget> _states(BuildContext context) => [
        _chips(
            ['Đang tải', 'Danh sách rỗng', 'Lỗi', 'Mất mạng', 'Chưa vào nhóm']),
        const SizedBox(height: 16),
        if (_filter == 'Đang tải')
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator()))
        else if (_filter == 'Danh sách rỗng')
          const SurfaceCard(
              child: Text('Tủ lạnh đang trống. Thêm thực phẩm để bắt đầu.'))
        else if (_filter == 'Lỗi' || _filter == 'Mất mạng')
          SurfaceCard(
              child: Column(children: [
            Text(_filter == 'Lỗi'
                ? 'Không tải được dữ liệu.'
                : 'Không có kết nối mạng.'),
            TextButton.icon(
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'))
          ]))
        else
          SurfaceCard(
              child: Column(children: [
            const Text(
                'Bạn chưa vào nhóm gia đình. Tạo nhóm hoặc nhờ trưởng nhóm thêm bạn.'),
            const SizedBox(height: 8),
            FilledButton(
                onPressed: () =>
                    _form(context, 'Tạo nhóm gia đình', ['Tên nhóm']),
                child: const Text('Tạo nhóm')),
            Text(
                'Username của bạn: ${_username(context.watch<AuthProvider>())}')
          ])),
      ];

  Widget _searchBox(String label) => TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
          labelText: label, prefixIcon: const Icon(Icons.search)));
  Widget _chips(List<String> labels) => Wrap(spacing: 8, children: [
        for (final label in labels)
          ChoiceChip(
              label: Text(label),
              selected: _filter == label,
              onSelected: (_) => setState(() => _filter = label))
      ]);
  Widget _heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium));
  Widget _metric(String label, String value) => SurfaceCard(
          child: Column(children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        Text(label)
      ]));
  Widget _row(String title, String subtitle,
          {VoidCallback? onEdit,
          Widget? leading,
          IconData editIcon = Icons.edit_outlined,
          String editTooltip = 'Sửa',
          VoidCallback? onDelete}) =>
      Card(
          child: ListTile(
              leading: leading ??
                  const CircleAvatar(child: Icon(Icons.fastfood_outlined)),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (onEdit != null)
                  IconButton(
                      tooltip: editTooltip,
                      onPressed: onEdit,
                      icon: Icon(editIcon)),
                if (onDelete != null)
                  IconButton(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.red))
              ])));
  Widget _action(BuildContext context, String text, VoidCallback action) =>
      SizedBox(
          width: double.infinity,
          child: FilledButton.tonal(onPressed: action, child: Text(text)));

  Future<void> _form(
      BuildContext context, String title, List<String> fields) async {
    final controllers = fields.map((_) => TextEditingController()).toList();
    final hasPhotoField = fields.any((field) => field.contains('Ảnh'));
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => Padding(
            padding: EdgeInsets.fromLTRB(
                20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
            child: SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  for (var index = 0; index < fields.length; index++)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextField(
                            controller: controllers[index],
                            obscureText: fields[index]
                                .toLowerCase()
                                .contains('mật khẩu'),
                            decoration: InputDecoration(
                                labelText: fields[index],
                                suffixIcon: fields[index].contains('Ảnh')
                                    ? IconButton(
                                        tooltip: 'Chụp ảnh',
                                        onPressed: () =>
                                            _toast(context, 'Mở chụp ảnh'),
                                        icon: const Icon(
                                            Icons.photo_camera_outlined))
                                    : null))),
                  if (hasPhotoField)
                    OutlinedButton.icon(
                        onPressed: () => _toast(context, 'Chọn ảnh đại diện'),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Chọn ảnh')),
                  const SizedBox(height: 8),
                  FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _toast(context, 'Đã lưu thông tin');
                      },
                      child: Text(title == 'Đổi mật khẩu' ? 'Đổi' : 'Lưu'))
                ]))));
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  Future<void> _confirm(BuildContext context, String message) async {
    await _confirmWithAction(
        context, message, () => _toast(context, 'Đã xác nhận'));
  }

  Future<void> _confirmWithAction(
      BuildContext context, String message, VoidCallback action) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Xác nhận'),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Hủy')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Xác nhận'))
                ]));
    if (yes == true && context.mounted) action();
  }

  Future<String?> _askText(BuildContext context, String title,
      {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Lưu')),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _logout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text('Bạn có muốn đăng xuất khỏi tài khoản này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && context.mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _username(AuthProvider auth) {
  final username = (auth.user['username'] ??
          auth.user['userName'] ??
          auth.user['handle'] ??
          '')
      .toString()
      .trim();
  if (username.isNotEmpty) return username;
  final email = (auth.user['email'] ?? '').toString().trim();
  if (email.contains('@')) return email.substring(0, email.indexOf('@'));
  final id = auth.user['id'] ?? auth.user['userId'] ?? auth.user['user_id'];
  return id == null ? 'Chưa thiết lập' : 'user$id';
}
