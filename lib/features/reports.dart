import 'package:flutter/material.dart';

import '../api.dart';
import 'common.dart';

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
    String empty,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: cs.secondaryContainer,
                  child: Icon(icon, color: cs.onSecondaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Text(empty, style: TextStyle(color: cs.onSurfaceVariant)),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text(str(i, 'foodName'))),
                    Text(
                      '${amount(i['quantity'])} ${str(i, 'unitName')}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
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
            label: const Text('Chọn khoảng ngày'),
          ),
        ],
      ),
      SectionTitle('${shortDate(isoDay(from))} – ${shortDate(isoDay(to))}'),
      ready((data) {
        final purchase = breakdown(
          'Đã mua',
          Icons.shopping_bag_outlined,
          rows(data['purchased']),
          'Chưa ghi nhận món đã mua trong khoảng ngày này.',
        );
        final consume = breakdown(
          'Đã sử dụng',
          Icons.restaurant_outlined,
          rows(data['consumed']),
          'Chưa ghi nhận thực phẩm đã dùng trong khoảng ngày này.',
        );
        return LayoutBuilder(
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
        );
      }),
    ],
  );
}
