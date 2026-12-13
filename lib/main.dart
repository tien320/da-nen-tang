import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'account.dart';
import 'admin.dart';
import 'api.dart';
import 'auth.dart';
import 'design.dart';
import 'features/fridge.dart';
import 'features/meals.dart';
import 'features/recipes.dart';
import 'features/reports.dart';
import 'features/shopping.dart';
import 'overview.dart';
import 'push.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DichoApp(api: Api()));
}

class DichoApp extends StatefulWidget {
  const DichoApp({super.key, required this.api});
  final Api api;
  @override
  State<DichoApp> createState() => _DichoAppState();
}

class _DichoAppState extends State<DichoApp> {
  late Future<void> startup = widget.api.restore();
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi chợ tiện lợi',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: FutureBuilder<void>(
      future: startup,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (state.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ErrorNotice(
                  state.error!,
                  retry: () => setState(() => startup = widget.api.restore()),
                ),
              ),
            ),
          );
        }
        return ListenableBuilder(
          listenable: widget.api,
          builder: (context, _) => widget.api.signedIn
              ? HomeShell(api: widget.api)
              : AuthPage(api: widget.api),
        );
      },
    ),
  );
}

const _destinations = [
  (Icons.wb_sunny_outlined, 'Hôm nay'),
  (Icons.shopping_basket_outlined, 'Đi chợ'),
  (Icons.kitchen_outlined, 'Tủ lạnh'),
  (Icons.restaurant_menu, 'Thực đơn'),
  (Icons.bar_chart_outlined, 'Báo cáo'),
  (Icons.group_outlined, 'Gia đình & tài khoản'),
  (Icons.admin_panel_settings_outlined, 'Quản trị'),
  (Icons.menu_book_outlined, 'Công thức'),
];

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.api});
  final Api api;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final push = ExpiryPush(widget.api);
  int index = 0;
  Api get api => widget.api;
  bool get admin => api.user['role'] == 'admin';
  bool get hasGroup => api.user['groupId'] != null;

  @override
  void initState() {
    super.initState();
    unawaited(restorePush());
  }

  Future<void> restorePush() async {
    try {
      if (await push.enabled() && mounted) await enablePush();
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  Future<void> enablePush() => push.connect(
    onMessage: (body) {
      if (mounted) showMessage(context, body);
    },
    onOpen: () {
      if (mounted) navigate(2);
    },
  );
  @override
  void dispose() {
    push.dispose();
    super.dispose();
  }

  void navigate(int next) {
    if (!hasGroup && ((next >= 1 && next <= 4) || next == 7)) {
      next = 5;
      showMessage(
        context,
        'Hãy tạo hoặc tham gia nhóm gia đình để dùng chức năng này.',
      );
    }
    setState(() => index = next);
  }

  Future<void> more() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 4; i < (admin ? 7 : 6); i++)
              ListTile(
                leading: Icon(_destinations[i].$1),
                title: Text(_destinations[i].$2),
                selected: i == index,
                onTap: () => Navigator.pop(ctx, i),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (choice != null && mounted) navigate(choice);
  }

  Widget _page(int selected) => switch (selected) {
    0 => DashboardPage(api: api, navigate: navigate),
    1 => ShoppingPage(api: api),
    2 => FridgePage(api: api),
    7 => CookbookPage(api: api, openMeals: () => navigate(3)),
    3 => MealsPage(
      api: api,
      initialCookbook: selected == 7,
      onModeChanged: (recipes) => navigate(recipes ? 7 : 3),
    ),
    4 => ReportsPage(api: api),
    5 => AccountPage(api: api, push: push, enablePush: enablePush),
    _ => AdminPage(api: api),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final selected =
        (!admin && index == 6) ||
            (!hasGroup && ((index > 0 && index < 5) || index == 7))
        ? 0
        : index;
    final page = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SizedBox.expand(child: _page(selected)),
      ),
    );
    if (!wide) {
      return Scaffold(
        appBar: AppBar(
          title: const Brand(),
          actions: [
            IconButton(
              tooltip: 'Thêm',
              icon: const Icon(Icons.more_horiz),
              onPressed: more,
            ),
            IconButton(
              tooltip: 'Gia đình & tài khoản',
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => navigate(5),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(top: false, child: page),
        bottomNavigationBar: selected > 3 && selected != 7
            ? SafeArea(
                child: TextButton.icon(
                  onPressed: () => navigate(0),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Về Hôm nay'),
                ),
              )
            : NavigationBar(
                selectedIndex: selected > 3 ? 4 : selected,
                onDestinationSelected: (i) => navigate(i == 4 ? 7 : i),
                destinations: [
                  for (final d in _destinations.take(4))
                    NavigationDestination(icon: Icon(d.$1), label: d.$2),
                  const NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    label: 'Công thức',
                  ),
                ],
              ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 216,
              decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: line)),
              ),
              child: Material(
                color: const Color(0xffedf2e9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(24, 32, 16, 30),
                      child: Brand(),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final i in [0, 1, 2, 3, 7, 4, 5, if (admin) 6])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                selectedTileColor: const Color(0xffd5e5d5),
                                selectedColor: forest,
                                selected: i == selected,
                                leading: Icon(_destinations[i].$1),
                                title: Text(
                                  _destinations[i].$2,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: i == selected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                                onTap: () => navigate(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.account_circle_outlined),
                      title: Text(
                        api.user['name'] ?? '',
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '@${api.user['username']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => navigate(5),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            Expanded(child: page),
          ],
        ),
      ),
    );
  }
}
