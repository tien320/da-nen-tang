import 'package:flutter/material.dart';

import 'api.dart';
import 'design.dart';
import 'features/common.dart' show RowData, rows, isoDay, shortDate;

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.api, required this.navigate});
  final Api api;
  final ValueChanged<int> navigate;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

typedef _DayData = ({
  List<RowData> lists,
  List<RowData> meals,
  List<RowData> due,
});

class _DashboardPageState extends State<DashboardPage> {
  late Future<_DayData?> data = fetch();

  Future<_DayData?> fetch({bool refresh = false}) async {
    if (refresh) await widget.api.reloadUser();
    if (widget.api.user['groupId'] == null) return null;
    final date = isoDay(DateTime.now());
    final results = await Future.wait([
      widget.api.get('shopping'),
      widget.api.get('meal', {'date': date}),
      widget.api.get('notifications'),
    ]);
    return (
      lists: rows(results[0]).where((item) => item['date'] == date).toList(),
      meals: rows(results[1]),
      due: rows(results[2]),
    );
  }

  Future<void> reload() async {
    final next = fetch(refresh: true);
    setState(() => data = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the error and offers a retry.
    }
  }

  Widget _quickTile({
    required String title,
    required String countText,
    required String asset,
    required IconData icon,
    required int target,
    Color badgeColor = forest,
  }) {
    return InkWell(
      onTap: () => widget.navigate(target),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          image: DecorationImage(image: AssetImage(asset), fit: BoxFit.cover),
          border: Border.all(color: line, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x330d2118), Color(0xd60f2b20)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xe6ffffff),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 18, color: forest),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              countText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget summary(
    String title,
    IconData icon,
    int target,
    String empty,
    List<(String, String)> items, {
    Color accent = forest,
    Color accentBg = softGreen,
  }) {
    void open() => widget.navigate(target);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: ink,
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: open,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  child: const Text('Mở'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  empty,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              )
            else
              for (final (name, detail) in items.take(3))
                InkWell(
                  onTap: open,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 7, color: accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (detail.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: paper,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              detail,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            if (items.length > 3) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: open,
                child: Text('Xem tất cả (${items.length})'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget familyPrompt() => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Image.asset(
          'assets/banner_shopping.jpg',
          height: 140,
          fit: BoxFit.cover,
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kết nối gia đình',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Tạo nhóm hoặc nhờ trưởng nhóm thêm @${widget.api.user['username']}.',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => widget.navigate(5),
                    icon: const Icon(Icons.group_add_outlined),
                    label: const Text('Thiết lập nhóm'),
                  ),
                  OutlinedButton.icon(
                    onPressed: reload,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Cập nhật'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context)
        .formatFullDate(DateTime.now());
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 700;
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(wide ? 26 : 16),
            children: [
              VisualBanner(
                asset: 'assets/market.jpg',
                badge: date,
                title: 'Chào ${widget.api.user['name'] ?? 'bạn'}!',
                height: wide ? 176 : 156,
                action: IconButton.filled(
                  onPressed: reload,
                  tooltip: 'Làm mới',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xe6ffffff),
                    foregroundColor: forest,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
              const SizedBox(height: 16),
              FutureBuilder<_DayData?>(
                future: data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return ErrorNotice(snapshot.error!, retry: reload);
                  }
                  final day = snapshot.data;
                  if (day == null) return familyPrompt();

                  final quickGrid = GridView.count(
                    crossAxisCount: wide ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: wide ? 1.55 : 1.45,
                    children: [
                      _quickTile(
                        title: 'Đi chợ',
                        countText: '${day.lists.length} danh sách',
                        asset: 'assets/banner_shopping.jpg',
                        icon: Icons.shopping_basket_rounded,
                        target: 1,
                      ),
                      _quickTile(
                        title: 'Tủ lạnh',
                        countText: day.due.isEmpty
                            ? 'Ổn định'
                            : '${day.due.length} sắp hết',
                        asset: 'assets/banner_fridge.jpg',
                        icon: Icons.kitchen_rounded,
                        target: 2,
                        badgeColor: day.due.isEmpty ? forest : warmAmber,
                      ),
                      _quickTile(
                        title: 'Thực đơn',
                        countText: '${day.meals.length} món',
                        asset: 'assets/banner_meals.jpg',
                        icon: Icons.restaurant_menu_rounded,
                        target: 3,
                      ),
                      _quickTile(
                        title: 'Báo cáo',
                        countText: 'Thống kê',
                        asset: 'assets/market.jpg',
                        icon: Icons.bar_chart_rounded,
                        target: 4,
                      ),
                    ],
                  );

                  final shopping = summary(
                    'Đi chợ hôm nay',
                    Icons.shopping_basket_rounded,
                    1,
                    'Chưa có danh sách hôm nay.',
                    [
                      for (final r in day.lists)
                        (
                          r['name'] as String,
                          r['assignToUsername'] == ''
                              ? 'Chưa giao'
                              : '@${r['assignToUsername']}',
                        ),
                    ],
                  );
                  final meals = summary(
                    'Bữa ăn hôm nay',
                    Icons.restaurant_menu_rounded,
                    3,
                    'Chưa lên thực đơn hôm nay.',
                    [
                      for (final r in day.meals)
                        (
                          (r['dishName'] ?? r['foodName']) as String,
                          'Bữa ${r['name']}',
                        ),
                    ],
                  );
                  final due = summary(
                    'Sắp hết hạn',
                    Icons.warning_amber_rounded,
                    2,
                    'Không có thực phẩm sắp hết hạn.',
                    [
                      for (final r in day.due)
                        (
                          r['foodName'] as String,
                          shortDate(r['useWithin'] as String),
                        ),
                    ],
                    accent: day.due.isEmpty ? forest : warmAmber,
                    accentBg: day.due.isEmpty ? softGreen : warmAmberBg,
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      quickGrid,
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: shopping),
                            const SizedBox(width: 14),
                            Expanded(child: meals),
                          ],
                        )
                      else ...[
                        shopping,
                        const SizedBox(height: 12),
                        meals,
                      ],
                      const SizedBox(height: 12),
                      due,
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
