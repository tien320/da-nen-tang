import 'package:flutter/material.dart';

import '../api.dart';
import 'common.dart';
import 'photo.dart';

class FridgePage extends StatefulWidget {
  const FridgePage({super.key, required this.api});
  final Api api;
  @override
  State<FridgePage> createState() => _FridgePageState();
}

class _FridgePageState extends LoadedPage<FridgePage, List<List<RowData>>> {
  bool catalog = false;
  String query = '';
  String category = '';
  bool expiring = false;
  Api get api => widget.api;
  @override
  Future<List<List<RowData>>> fetch() => Future.wait(
    [
      'fridge',
      'food',
      'food/category',
      'food/unit',
    ].map((p) async => rows(await api.get(p))),
  );
  int? daysRemaining(RowData item) {
    final end = DateTime.tryParse(str(item, 'useWithin'));
    if (end == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  String expiryLabel(RowData item) {
    final days = daysRemaining(item);
    if (days == null) return '';
    if (days < 0) return 'Đã hết hạn';
    if (days == 0) return 'Hết hạn hôm nay';
    if (days <= 3) return 'Còn $days ngày';
    return 'HSD ${shortDate(str(item, 'useWithin'))}';
  }

  Future<void> foodForm(
    List<RowData> categories,
    List<RowData> units, [
    RowData? food,
  ]) async {
    if (categories.isEmpty || units.isEmpty) {
      message(
        context,
        'Cần có loại thực phẩm và đơn vị đo. Hãy liên hệ quản trị viên.',
      );
      return;
    }
    final item = food ?? {};
    final changed = await editEntry(
      context,
      food == null ? 'Thêm thực phẩm' : 'Sửa thực phẩm',
      [
        EntryField('name', 'Tên thực phẩm', value: str(item, 'name')),
        EntryField(
          'foodCategoryName',
          'Loại thực phẩm',
          type: FieldType.select,
          options: names(categories),
          value: str(item, 'foodCategoryName'),
        ),
        EntryField(
          'unitName',
          'Đơn vị đo',
          type: FieldType.select,
          options: names(units),
          value: str(item, 'unitName'),
        ),
        EntryField(
          'image',
          'Chọn ảnh',
          type: FieldType.photo,
          value: str(item, 'image'),
          optional: true,
        ),
      ],
      (v) async {
        if (food == null) {
          await api.post('food', v);
        } else {
          await api.put('food', {
            'name': food['name'],
            'newName': v['name'],
            'newCategory': v['foodCategoryName'],
            'newUnit': v['unitName'],
            'image': v['image'],
          });
        }
      },
    );
    if (changed) reload();
  }

  Future<void> itemForm(
    List<RowData> foods,
    List<RowData> stock, [
    RowData? entry,
  ]) async {
    final item = entry ?? {};
    final used = stock
        .where((i) => i['id'] != item['id'])
        .map((i) => i['foodName'])
        .toSet();
    final options = names(foods)..removeWhere(used.contains);
    if (options.isEmpty) {
      message(
        context,
        foods.isEmpty ? 'Hãy thêm nguyên liệu trong mục Thực phẩm trước.' : 'Mỗi thực phẩm đã có một mục trong tủ. Bạn có thể chỉnh số lượng hiện có.',
      );
      return;
    }
    final changed = await editEntry(
      context,
      entry == null ? 'Cất vào tủ lạnh' : 'Sửa mục trong tủ',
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
          value: entry == null ? '1' : amount(item['quantity']),
        ),
        EntryField(
          'useWithin',
          'Hạn sử dụng',
          type: FieldType.day,
          value: entry == null
              ? isoDay(DateTime.now().add(const Duration(days: 3)))
              : str(item, 'useWithin'),
        ),
        EntryField(
          'location',
          'Vị trí trong tủ',
          optional: true,
          value: str(item, 'location'),
        ),
        EntryField('note', 'Ghi chú', optional: true, value: str(item, 'note')),
      ],
      (v) async {
        if (entry == null) {
          await api.post('fridge', v);
        } else {
          await api.put('fridge', {
            'itemId': entry['id'],
            'newFoodName': v['foodName'],
            'newQuantity': v['quantity'],
            'newUseWithin': v['useWithin'],
            'newLocation': v['location'],
            'newNote': v['note'],
          });
        }
      },
    );
    if (changed) reload();
  }

  Future<void> consume(RowData item) async {
    final changed = await editEntry(
      context,
      'Đã dùng ${str(item, 'foodName')}',
      [
        EntryField(
          'quantity',
          'Số lượng đã dùng (${str(item, 'unitName')})',
          type: FieldType.number,
          value: amount(item['quantity']),
          limit: double.tryParse(str(item, 'quantity')),
        ),
      ],
      (v) async => await api.post('fridge/consume', {
        'itemId': item['id'],
        'quantity': v['quantity'],
      }),
      submit: 'Ghi nhận',
    );
    if (changed) reload();
  }

  Future<void> remove(RowData item, bool isFood) async {
    final name = str(item, isFood ? 'name' : 'foodName');
    if (await confirmDelete(context, name) && mounted) {
      await change(
        () => api.delete(isFood ? 'food' : 'fridge', {
          if (isFood) 'name': name else 'foodName': name,
        }),
      );
    }
  }

  Widget stockCard(RowData item, List<RowData> foods, List<RowData> stock) {
    final days = daysRemaining(item);
    final subtitle = [
      str(item, 'foodCategoryName'),
      str(item, 'location'),
    ].where((v) => v.isNotEmpty).join(' · ');
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  child: Icon(
                    Icons.kitchen_outlined,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        str(item, 'foodName'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                RowMenu(
                  edit: () => itemForm(foods, stock, item),
                  remove: () => remove(item, false),
                ),
              ],
            ),
            if (str(item, 'note').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(str(item, 'note')),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${amount(item['quantity'])} ${str(item, 'unitName')}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  expiryLabel(item),
                  style: TextStyle(
                    color: days != null && days <= 3
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => consume(item),
                  icon: const Icon(Icons.restaurant_outlined, size: 16),
                  label: const Text('Đã dùng'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Tủ lạnh',
    children: [
      ready((bundle) {
        final [stock, foods, categories, units] = bundle;
        final options = names(categories);
        final source = catalog ? foods : stock;
        final items =
            source
                .where(
                  (i) =>
                      str(
                        i,
                        catalog ? 'name' : 'foodName',
                      ).toLowerCase().contains(query.toLowerCase()) &&
                      (category.isEmpty ||
                          str(i, 'foodCategoryName') == category) &&
                      (catalog || !expiring || (daysRemaining(i) ?? 999) <= 3),
                )
                .toList()
              ..sort(
                (a, b) => str(
                  a,
                  catalog ? 'name' : 'useWithin',
                ).compareTo(str(b, catalog ? 'name' : 'useWithin')),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Trong tủ')),
                    ButtonSegment(value: true, label: Text('Thực phẩm')),
                  ],
                  selected: {catalog},
                  onSelectionChanged: (v) => setState(() => catalog = v.first),
                ),
                FilledButton.icon(
                  onPressed: () => catalog
                      ? foodForm(categories, units)
                      : itemForm(foods, stock),
                  icon: const Icon(Icons.add),
                  label: Text(catalog ? 'Thêm thực phẩm' : 'Cất vào tủ'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SearchBox('Tìm thực phẩm', (s) => setState(() => query = s)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Lọc theo loại',
                  onSelected: (s) => setState(() => category = s),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: '', child: Text('Tất cả loại')),
                    for (final name in options)
                      PopupMenuItem(value: name, child: Text(name)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.tune, size: 17),
                    label: Text(category.isEmpty ? 'Tất cả loại' : category),
                  ),
                ),
                if (!catalog)
                  FilterChip(
                    label: const Text('Cần dùng sớm'),
                    selected: expiring,
                    onSelected: (v) => setState(() => expiring = v),
                  ),
              ],
            ),
            SectionTitle(
              catalog ? 'Thực phẩm của gia đình' : 'Thực phẩm đang bảo quản',
              count: items.length,
            ),
            if (items.isEmpty)
              EmptyPanel(
                icon: catalog ? Icons.eco_outlined : Icons.kitchen_outlined,
                title: source.isEmpty
                    ? (catalog ? 'Chưa có thực phẩm' : 'Tủ lạnh đang trống')
                    : 'Không tìm thấy thực phẩm',
                detail: !catalog && foods.isEmpty
                    ? 'Thêm nguyên liệu vào danh mục để bắt đầu theo dõi.'
                    : null,
                action: !catalog && foods.isEmpty
                    ? TextButton(
                        onPressed: () => setState(() => catalog = true),
                        child: const Text('Mở danh mục thực phẩm'),
                      )
                    : null,
              ),
            for (final item in items)
              if (catalog)
                Card(
                  child: ListTile(
                    leading:
                        photoThumbnail(item['image']) ??
                        const Icon(Icons.eco_outlined),
                    title: Text(str(item, 'name')),
                    subtitle: Text(
                      '${str(item, 'foodCategoryName')} · ${str(item, 'unitName')}',
                    ),
                    trailing: RowMenu(
                      edit: () => foodForm(categories, units, item),
                      remove: () => remove(item, true),
                    ),
                  ),
                )
              else
                stockCard(item, foods, stock),
          ],
        );
      }),
    ],
  );
}
