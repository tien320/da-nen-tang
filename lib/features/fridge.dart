import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'photo.dart';
import 'quick_food.dart';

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
      'notifications',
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
    if (days == null) return 'Không có hạn';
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
    final options = names(foods);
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
          createOption: () async {
            final f = await createFood(context, api);
            if (f == null) return null;
            foods.add(f);
            return f['name'] as String;
          },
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
          suggest: (v) => suggestExpiry(context, api, foods, v),
          optional: true,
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

  Widget stockCard(
    RowData item,
    List<RowData> foods,
    List<RowData> stock,
    Map<String, RowData> foodMap,
  ) {
    final days = daysRemaining(item);
    final food = foodMap[str(item, 'foodName')];
    final subtitle = [
      str(item, 'foodCategoryName'),
      str(item, 'location'),
    ].where((v) => v.isNotEmpty).join(' · ');
    final urgent = days != null && days <= 3;
    final expired = days != null && days < 0;
    final badgeBg = expired
        ? coralRedBg
        : urgent
        ? warmAmberBg
        : softGreen;
    final badgeFg = expired
        ? coralRed
        : urgent
        ? warmAmber
        : forest;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                foodVisual(
                  image: food?['image'] as String?,
                  category: str(item, 'foodCategoryName'),
                  name: str(item, 'foodName'),
                  size: 52,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        str(item, 'foodName'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: ink,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                    ],
                  ),
                ),
                RowMenu(
                  discard: () async {
                    if (await confirmDelete(
                          context,
                          'Bỏ đi ${str(item, 'foodName')} và ghi nhận lãng phí',
                        ) &&
                        mounted) {
                      final ok = await editEntry(
                        context,
                        'Bỏ đi thực phẩm',
                        [
                          const EntryField(
                            'reason',
                            'Lý do',
                            type: FieldType.select,
                            options: ['Hết hạn', 'Hư hỏng', 'Khác'],
                          ),
                          EntryField(
                            'quantity',
                            'Số lượng bỏ đi',
                            type: FieldType.number,
                            value: amount(item['quantity']),
                            limit: (item['quantity'] as num).toDouble(),
                          ),
                        ],
                        (v) async => api.post('fridge/discard', {
                          'itemId': item['id'],
                          ...v,
                        }),
                      );
                      if (ok) reload();
                    }
                  },
                  edit: () => itemForm(foods, stock, item),
                  remove: () => remove(item, false),
                ),
              ],
            ),
            if (str(item, 'note').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  str(item, 'note'),
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: line),
                  ),
                  child: Text(
                    '${amount(item['quantity'])} ${str(item, 'unitName')}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (expiryLabel(item).isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      expiryLabel(item),
                      style: TextStyle(
                        color: badgeFg,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => consume(item),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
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
    banner: const VisualBanner(
      asset: 'assets/banner_fridge.jpg',
      badge: 'Theo dõi hạn sử dụng',
      title: 'Tủ lạnh gia đình',
    ),
    children: [
      ready((bundle) {
        final [stock, foods, categories, units, notifications] = bundle;
        final dueIds = notifications.map((i) => i['id']).toSet();
        final foodMap = {for (final f in foods) str(f, 'name'): f};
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
                      (catalog || !expiring || dueIds.contains(i['id'])),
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
            const SizedBox(height: 14),
            SearchBox('Tìm thực phẩm', (s) => setState(() => query = s)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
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
                    avatar: const Icon(Icons.tune, size: 17, color: forest),
                    label: Text(category.isEmpty ? 'Tất cả loại' : category),
                  ),
                ),
                if (!catalog)
                  FilterChip(
                    label: const Text('Sắp hết hạn'),
                    selected: expiring,
                    onSelected: (v) => setState(() => expiring = v),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              EmptyPanel(
                icon: catalog ? Icons.eco_outlined : Icons.kitchen_outlined,
                imageAsset: 'assets/banner_fridge.jpg',
                title: source.isEmpty
                    ? (catalog ? 'Chưa có thực phẩm' : 'Tủ lạnh đang trống')
                    : 'Không tìm thấy thực phẩm',
                action: !catalog && foods.isEmpty
                    ? FilledButton(
                        onPressed: () => setState(() => catalog = true),
                        child: const Text('Mở danh mục thực phẩm'),
                      )
                    : null,
              ),
            for (final item in items)
              if (catalog)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    leading: foodVisual(
                      image: item['image'] as String?,
                      category: str(item, 'foodCategoryName'),
                      name: str(item, 'name'),
                      size: 48,
                    ),
                    title: Text(
                      str(item, 'name'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${str(item, 'foodCategoryName')} · ${str(item, 'unitName')}',
                      style: const TextStyle(fontSize: 13, color: muted),
                    ),
                    trailing: RowMenu(
                      edit: () => foodForm(categories, units, item),
                      remove: () => remove(item, true),
                    ),
                  ),
                )
              else
                stockCard(item, foods, stock, foodMap),
          ],
        );
      }),
    ],
  );
}
