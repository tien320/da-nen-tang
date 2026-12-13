import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'photo.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.api});
  final Api api;
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends LoadedPage<ReportsPage, RowData> {
  late DateTime from;
  late DateTime to;
  int preset = 7;
  @override
  void initState() {
    to = DateTime.now();
    from = DateTime(to.year, to.month, to.day - 6);
    super.initState();
  }

  @override
  Future<RowData> fetch() async => Map<String, dynamic>.from(
    await widget.api.get('report', {'from': isoDay(from), 'to': isoDay(to)}),
  );
  void days(int value) {
    to = DateTime.now();
    from = DateTime(to.year, to.month, to.day - value + 1);
    preset = value;
    reload();
  }

  Future<void> choose() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      initialDateRange: DateTimeRange(start: from, end: to),
    );
    if (range != null && mounted) {
      from = range.start;
      to = range.end;
      preset = 0;
      reload();
    }
  }

  Widget breakdown(
    String title,
    IconData icon,
    List<RowData> items,
    String empty, {
    required Color accent,
    required Color accentBg,
  }) {
    final maxQty = items.fold<double>(0, (m, i) {
      final q = double.tryParse(str(i, 'quantity')) ?? 0;
      return q > m ? q : m;
    });
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent),
                ),
                const SizedBox(width: 12),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${items.length} món',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  empty,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    foodVisual(name: str(i, 'foodName'), size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  str(i, 'foodName'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${amount(i['quantity'])} ${str(i, 'unitName')}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: maxQty <= 0
                                  ? 0
                                  : ((double.tryParse(str(i, 'quantity')) ??
                                                0) /
                                            maxQty)
                                        .clamp(0.05, 1.0),
                              minHeight: 6,
                              backgroundColor: const Color(0xffe9eee9),
                              color: accent,
                            ),
                          ),
                        ],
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

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Báo cáo',
    banner: VisualBanner(
      asset: 'assets/market.jpg',
      badge: '${shortDate(isoDay(from))} – ${shortDate(isoDay(to))}',
      title: 'Thống kê tiêu dùng',
    ),
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final d in [7, 30])
            ChoiceChip(
              label: Text('$d ngày'),
              selected: preset == d,
              onSelected: (_) => days(d),
            ),
          OutlinedButton.icon(
            onPressed: choose,
            icon: const Icon(Icons.date_range_outlined, size: 18),
            label: const Text('Chọn ngày'),
          ),
        ],
      ),
      const SizedBox(height: 14),
      ready((data) {
        final purchase = breakdown(
          'Đã mua',
          Icons.shopping_bag_rounded,
          rows(data['purchased']),
          'Chưa có món đã mua.',
          accent: forest,
          accentBg: softGreen,
        );
        final consume = breakdown(
          'Đã sử dụng',
          Icons.restaurant_rounded,
          rows(data['consumed']),
          'Chưa có thực phẩm đã dùng.',
          accent: const Color(0xff99613f),
          accentBg: const Color(0xfff3e5d8),
        );
        final waste = breakdown(
          'Đã bỏ đi',
          Icons.delete_outline,
          rows(data['wasted']),
          'Chưa ghi nhận thực phẩm bỏ đi.',
          accent: const Color(0xff994433),
          accentBg: const Color(0xffffeee8),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            waste,
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 600
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: purchase),
                        const SizedBox(width: 12),
                        Expanded(child: consume),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [purchase, const SizedBox(height: 12), consume],
                    ),
            ),
          ],
        );
      }),
    ],
  );
}
