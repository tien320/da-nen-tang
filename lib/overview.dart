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

  Widget summary(
    String title,
    IconData icon,
    int target,
    String empty,
    List<(String, String)> items,
  ) {
    void open() => widget.navigate(target);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: forest),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Mở $title',
                  onPressed: open,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Text(empty, style: const TextStyle(color: muted)),
              )
            else
              for (final (name, detail) in items.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(name),
                    subtitle: detail.isEmpty ? null : Text(detail),
                    onTap: open,
                  ),
                ),
            if (items.length > 3)
              TextButton(
                onPressed: open,
                child: Text('Xem tất cả (${items.length})'),
              ),
          ],
        ),
      ),
    );
  }

  Widget familyPrompt() => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.groups_outlined, color: forest, size: 32),
          const SizedBox(height: 10),
          const Text(
            'Nhóm gia đình',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Tạo nhóm để bắt đầu đi chợ cùng nhau, hoặc nhờ trưởng nhóm thêm bạn bằng tên @${widget.api.user['username']}.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => widget.navigate(5),
            icon: const Icon(Icons.group_add_outlined),
            label: const Text('Thiết lập gia đình'),
          ),
          TextButton.icon(
            onPressed: reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Đã được thêm? Cập nhật nhóm'),
          ),
        ],
      ),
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
            padding: EdgeInsets.all(wide ? 28 : 18),
            children: [
              Row(
                children: [
                  const Expanded(child: PageHeading('Hôm nay')),
                  IconButton(
                    onPressed: reload,
                    tooltip: 'Cập nhật tổng quan',
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                constraints: BoxConstraints(minHeight: wide ? 196 : 154),
                padding: const EdgeInsets.all(24),
                alignment: Alignment.bottomLeft,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: forest,
                  image: const DecorationImage(
                    image: AssetImage('assets/market.jpg'),
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xde153924),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          date,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Chào ${widget.api.user['name'] ?? 'bạn'}!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: wide ? 34 : 26,
                            fontWeight: FontWeight.w700,
                            height: 1.16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FutureBuilder<_DayData?>(
                future: data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return ErrorNotice(snapshot.error!, retry: reload);
                  }
                  final day = snapshot.data;
                  if (day == null) return familyPrompt();
                  final shopping = summary(
                    'Đi chợ hôm nay',
                    Icons.shopping_basket_outlined,
                    1,
                    'Hôm nay chưa có danh sách đi chợ.',
                    [
                      for (final r in day.lists)
                        (
                          r['name'] as String,
                          r['assignToUsername'] == ''
                              ? 'Chưa phân công'
                              : 'Người đi chợ: @${r['assignToUsername']}',
                        ),
                    ],
                  );
                  final meals = summary(
                    'Bữa ăn hôm nay',
                    Icons.restaurant_menu_outlined,
                    3,
                    'Gia đình chưa lên thực đơn cho hôm nay.',
                    [
                      for (final r in day.meals)
                        (r['foodName'] as String, 'Bữa ${r['name']}'),
                    ],
                  );
                  final due = summary(
                    'Sắp hết hạn',
                    Icons.kitchen_outlined,
                    2,
                    'Tủ lạnh không có thực phẩm hết hạn trong ba ngày tới.',
                    [
                      for (final r in day.due)
                        (
                          r['foodName'] as String,
                          'Hạn dùng ${shortDate(r['useWithin'] as String)}',
                        ),
                    ],
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                        const SizedBox(height: 14),
                        meals,
                      ],
                      const SizedBox(height: 14),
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
