import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'photo.dart';
import 'quick_food.dart';
import 'recipes.dart';

class MealsPage extends StatefulWidget {
  const MealsPage({
    super.key,
    required this.api,
    this.initialCookbook = false,
    this.onModeChanged,
  });
  final bool initialCookbook;
  final ValueChanged<bool>? onModeChanged;
  final Api api;
  @override
  State<MealsPage> createState() => _MealsPageState();
}

class _MealsPageState extends LoadedPage<MealsPage, List<List<RowData>>> {
  DateTime day = DateTime.now();
  late bool cookbook = widget.initialCookbook;
  bool completeOnly = false;
  void switchMode(bool value) {
    setState(() {
      cookbook = value;
      search = '';
    });
    widget.onModeChanged?.call(value);
  }

  @override
  void didUpdateWidget(MealsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCookbook != widget.initialCookbook) {
      cookbook = widget.initialCookbook;
      search = '';
    }
  }

  bool suggestions = false;
  String search = '';
  Api get api => widget.api;
  @override
  Future<List<List<RowData>>> fetch() => Future.wait(
    [
      'meal',
      'recipe',
      'recipe/suggestions',
      'food',
    ].map((p) async => rows(await api.get(p))),
  );
  Future<void> plan(
    List<RowData> foods, {
    RowData? original,
    String? foodName,
    String? slot,
    RowData? recipe,
  }) async {
    final options = names(foods);
    if (options.isEmpty) {
      message(
        context,
        'Thêm nguyên liệu trong Tủ lạnh → Thực phẩm để lên lịch bữa ăn.',
      );
      return;
    }
    final item = original ?? {};
    final changed = await editEntry(
      context,
      original == null ? 'Lên lịch bữa ăn' : 'Sửa lịch bữa ăn',
      [
        EntryField(
          'timestamp',
          'Ngày ăn',
          type: FieldType.day,
          value: original == null ? isoDay(day) : str(item, 'timestamp'),
        ),
        EntryField(
          'name',
          'Bữa ăn',
          type: FieldType.select,
          options: const ['sáng', 'trưa', 'tối'],
          value: slot ?? item['name'] ?? 'tối',
        ),
        EntryField(
          'dishName',
          'Tên món trong lịch',
          optional: true,
          value: recipe?['name'] as String? ?? str(item, 'dishName'),
        ),
        EntryField(
          'foodName',
          'Món ăn hoặc thực phẩm',
          type: FieldType.select,
          createOption: () async {
            final f = await createFood(context, api);
            if (f == null) return null;
            foods.add(f);
            return f['name'] as String;
          },
          options: options,
          value: foodName ?? str(item, 'foodName'),
        ),
      ],
      (v) async {
        if (original == null) {
          await api.post('meal', {
            ...v,
            if (recipe != null) 'recipeId': recipe['id'],
          });
        } else {
          await api.put('meal', {
            'planId': item['id'],
            'newFoodName': v['foodName'],
            'newName': v['name'],
            'newTimestamp': v['timestamp'],
            'newDishName': v['dishName'],
            'newRecipeId':
                v['foodName'] == item['foodName'] &&
                    v['dishName'] == item['dishName']
                ? item['recipeId']
                : null,
          });
        }
        day = DateTime.parse(v['timestamp']);
      },
    );
    if (changed) {
      if (mounted) switchMode(false);
      reload();
    }
  }

  Future<void> recipeForm(List<RowData> foods, [RowData? original]) async {
    final options = names(foods);
    if (options.isEmpty) {
      message(
        context,
        'Thêm nguyên liệu trong Tủ lạnh → Thực phẩm để viết công thức.',
      );
      return;
    }
    final item = original ?? {};
    final changed = await editEntry(
      context,
      original == null ? 'Viết công thức' : 'Sửa công thức',
      [
        EntryField('name', 'Tên công thức', value: str(item, 'name')),
        EntryField(
          'foodName',
          'Nguyên liệu chính',
          type: FieldType.select,
          options: options,
          value: str(item, 'foodName'),
        ),
        EntryField(
          'ingredients',
          'Nguyên liệu khác',
          type: FieldType.multiple,
          options: options,
          initialChoices: List<String>.from(item['ingredients'] ?? [])
            ..remove(item['foodName']),
        ),
        EntryField(
          'description',
          'Mô tả món ăn',
          value: str(item, 'description'),
        ),
        EntryField(
          'htmlContent',
          'Cách làm (mỗi bước một dòng)',
          type: FieldType.paragraph,
          value: str(item, 'htmlContent'),
        ),
      ],
      (v) async {
        final ingredients = {
          v['foodName'],
          ...v['ingredients'] as List<String>,
        }.toList();
        if (original == null) {
          await api.post('recipe', {...v, 'ingredients': ingredients});
        } else {
          await api.put('recipe', {
            'recipeId': item['id'],
            'newName': v['name'],
            'newFoodName': v['foodName'],
            'newDescription': v['description'],
            'newHtmlContent': v['htmlContent'],
            'newIngredients': ingredients,
          });
        }
      },
    );
    if (changed) reload();
  }

  Future<void> remove(RowData item, bool recipe) async {
    if (await confirmDelete(context, str(item, recipe ? 'name' : 'foodName')) &&
        mounted) {
      await change(
        () => api.delete(recipe ? 'recipe' : 'meal', {
          if (recipe) 'recipeId': item['id'] else 'planId': item['id'],
        }),
      );
    }
  }

  Future<void> pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (d != null && mounted) setState(() => day = d);
  }

  Widget week(List<RowData> meals) {
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Tuần trước',
                  onPressed: () => setState(
                    () => day = DateTime(day.year, day.month, day.day - 7),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: pickDay,
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: Text('Tháng ${day.month}, ${day.year}'),
                  ),
                ),
                IconButton(
                  tooltip: 'Tuần sau',
                  onPressed: () => setState(
                    () => day = DateTime(day.year, day.month, day.day + 7),
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
              children: List.generate(7, (index) {
                final d = DateTime(
                  monday.year,
                  monday.month,
                  monday.day + index,
                );
                final selected = isoDay(d) == isoDay(day);
                final any = meals.any((m) => m['timestamp'] == isoDay(d));
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: shortDate(isoDay(d)),
                    child: InkWell(
                      onTap: () => setState(() => day = d),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: selected ? scheme.primary : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              index == 6 ? 'CN' : 'T${index + 2}',
                              style: TextStyle(
                                fontSize: 12,
                                color: selected
                                    ? scheme.onPrimary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              '${d.day}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                              ),
                            ),
                            SizedBox(
                              height: 7,
                              child: any
                                  ? Icon(
                                      Icons.circle,
                                      size: 5,
                                      color: selected
                                          ? scheme.onPrimary
                                          : scheme.primary,
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget schedule(List<RowData> meals, List<RowData> foods) {
    final today = meals.where((m) => m['timestamp'] == isoDay(day));
    final foodMap = {for (final f in foods) str(f, 'name'): f};
    final slotMeta = {
      'sáng': (
        Icons.wb_twilight_rounded,
        const Color(0xffd97706),
        const Color(0xfffef3c7),
      ),
      'trưa': (
        Icons.wb_sunny_rounded,
        const Color(0xffb45309),
        const Color(0xffffedd5),
      ),
      'tối': (
        Icons.nights_stay_rounded,
        const Color(0xff1b4d3e),
        const Color(0xffe3efe7),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        week(meals),
        const SizedBox(height: 14),
        for (final slot in ['sáng', 'trưa', 'tối']) ...[
          Builder(
            builder: (context) {
              final (icon, fg, bg) = slotMeta[slot]!;
              final slotMeals = today.where((m) => m['name'] == slot).toList();
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: fg),
                      ),
                      title: Text(
                        'Bữa $slot',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: slotMeals.isEmpty
                          ? const Text(
                              'Chưa có món',
                              style: TextStyle(fontSize: 12, color: muted),
                            )
                          : null,
                      trailing: OutlinedButton.icon(
                        onPressed: () => plan(foods, slot: slot),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Thêm'),
                      ),
                    ),
                    for (final item in slotMeals)
                      Builder(
                        builder: (context) {
                          final food = foodMap[str(item, 'foodName')];
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.fromLTRB(
                              20,
                              2,
                              8,
                              2,
                            ),
                            leading: foodVisual(
                              image: food?['image'] as String?,
                              category:
                                  food?['foodCategoryName']?.toString() ?? '',
                              name: str(item, 'foodName'),
                              size: 36,
                            ),
                            title: Text(
                              str(item, 'dishName').isEmpty
                                  ? str(item, 'foodName')
                                  : str(item, 'dishName'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            onTap: item['recipeId'] == null
                                ? null
                                : () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => RecipeDetailPage(
                                          api: api,
                                          recipeId: item['recipeId'] as int,
                                          mealId: item['id'] as int,
                                          initialServings:
                                              item['servings'] as int?,
                                          initialCompleted:
                                              item['ingredientStatus'] ==
                                              'completed',
                                          openMeals: () {},
                                        ),
                                      ),
                                    );
                                    reload();
                                  },
                            subtitle: Text(switch (item['ingredientStatus']) {
                              'completed' => 'Đã nấu',
                              'enough' => 'Đủ nguyên liệu',
                              'missing' => 'Thiếu nguyên liệu',
                              'waiting' => 'Chờ đi chợ',
                              _ => 'Chưa có định lượng',
                            }),
                            trailing: RowMenu(
                              edit: () => plan(foods, original: item),
                              remove: () => remove(item, false),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget recipes(List<RowData> records, List<RowData> foods) {
    final foodMap = {for (final f in foods) str(f, 'name'): f};
    final items = records
        .where(
          (r) =>
              !completeOnly ||
              (r["ingredientCount"] != null &&
                  r["ingredientCount"] == r["availableCount"]),
        )
        .where(
          (r) => [
            str(r, 'name'),
            str(r, 'foodName'),
            ...(r['ingredients'] as List? ?? []).map((x) => x.toString()),
          ].join(' ').toLowerCase().contains(search.trim().toLowerCase()),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchBox(
          'Tìm tên món hoặc nguyên liệu',
          (s) => setState(() => search = s),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Gợi ý từ tủ lạnh'),
              avatar: const Icon(Icons.kitchen_outlined, size: 16),
              selected: suggestions,
              onSelected: (v) => setState(() {
                suggestions = v;
                completeOnly = false;
              }),
            ),
            FilterChip(
              label: const Text('Đủ nguyên liệu'),
              selected: completeOnly,
              onSelected: (v) => setState(() {
                completeOnly = v;
                suggestions = false;
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyPanel(
            icon: Icons.menu_book_outlined,
            imageAsset: 'assets/banner_meals.jpg',
            title: suggestions || completeOnly || search.isNotEmpty
                ? 'Chưa có công thức phù hợp'
                : 'Chưa có công thức',
            action: FilledButton.icon(
              onPressed: () => recipeForm(foods),
              icon: const Icon(Icons.add),
              label: const Text('Viết công thức'),
            ),
          ),
        for (final r in items)
          Builder(
            builder: (context) {
              final food = foodMap[str(r, 'foodName')];
              final avail = (r['availableCount'] as num?)?.toInt() ?? 0;
              final total = (r['ingredientCount'] as num?)?.toInt() ?? 1;
              final missing = (r['missingIngredients'] as List?)
                  ?.cast<String>();
              final steps = str(r, 'htmlContent')
                  .split('\n')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              final ratio = total == 0 ? 0.0 : (avail / total).clamp(0.0, 1.0);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  key: PageStorageKey('recipe-${r['id']}'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    str(r, 'name'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  leading: foodVisual(
                    image: food?['image'] as String?,
                    category: food?['foodCategoryName']?.toString() ?? '',
                    name: str(r, 'foodName'),
                    size: 44,
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$avail/$total nguyên liệu sẵn có',
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        const Text(
                          'Xem cách làm',
                          style: TextStyle(
                            color: forest,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 4,
                            backgroundColor: const Color(0xffe9eee9),
                            color: ratio >= 1.0 ? forest : warmAmber,
                          ),
                        ),
                      ],
                    ),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 4, 12, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (str(r, 'description').isNotEmpty) ...[
                      Text(
                        str(r, 'description'),
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in r['ingredients'] ?? [])
                          Chip(
                            avatar: missing == null
                                ? null
                                : Icon(
                                    missing.contains(s)
                                        ? Icons.remove_shopping_cart_outlined
                                        : Icons.check_circle_outline,
                                    color: missing.contains(s)
                                        ? warmAmber
                                        : forest,
                                    size: 17,
                                  ),
                            label: Text(s.toString()),
                          ),
                      ],
                    ),
                    if (missing != null && missing.isNotEmpty)
                      Text('Còn thiếu: ${missing.join(", ")}'),
                    const SectionTitle('Cách làm'),
                    for (int i = 0; i < steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: softGreen,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: forest,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SelectableText(
                                steps[i],
                                key: PageStorageKey(
                                  'instructions-${r['id']}-$i',
                                ),
                                style: const TextStyle(height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: () => plan(
                                foods,
                                foodName: str(r, 'foodName'),
                                recipe: r,
                              ),
                              icon: const Icon(
                                Icons.event_available_outlined,
                                size: 18,
                              ),
                              label: const Text('Lên lịch món này'),
                            ),
                          ),
                        ),
                        RowMenu(
                          edit: () => recipeForm(foods, r),
                          remove: () => remove(r, true),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Bữa ăn',
    key: ValueKey(cookbook),
    banner: VisualBanner(
      asset: 'assets/banner_meals.jpg',
      badge: 'Thực đơn & công thức',
      title: cookbook ? 'Công thức nấu ăn' : 'Bữa cơm gia đình',
    ),
    children: [
      ready((bundle) {
        final [meals, all, suggested, foods] = bundle;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!cookbook)
              TextButton.icon(
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Gợi ý món ăn'),
                onPressed: () => switchMode(true),
              ),
            if (!cookbook)
              TextButton.icon(
                icon: const Icon(Icons.shopping_cart_outlined),
                label: const Text('Nguyên liệu 7 ngày'),
                onPressed: () async {
                  final from = isoDay(day),
                      to = isoDay(day.add(const Duration(days: 6)));
                  try {
                    final summary = await api.get('meal/ingredient-summary', {
                      'from': from,
                      'to': to,
                    });
                    if (!mounted) return;
                    final missing = rows(summary['missing']);
                    final unknown = rows(summary['meals'])
                        .where((m) => m['status'] == 'unknown')
                        .length;
                    final yes = await showDialog<bool>(
                      context: this.context,
                      builder: (c) => AlertDialog(
                        title: const Text('Nguyên liệu còn thiếu'),
                        content: SingleChildScrollView(
                          child: Text(
                            missing.isEmpty
                                ? (unknown > 0
                                      ? '$unknown món chưa có đủ định lượng để kiểm tra.'
                                      : 'Đủ nguyên liệu cho lịch đã chọn.')
                                : missing
                                      .map(
                                        (i) =>
                                            '${i['foodName']}: ${amount(i['missingQuantity'])} ${i['unitName']}',
                                      )
                                      .join('\n'),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('Đóng'),
                          ),
                          if (missing.isNotEmpty)
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Thêm vào đi chợ'),
                            ),
                        ],
                      ),
                    );
                    if (yes == true) {
                      await change(
                        () => api.post('meal/ingredient-summary/shopping', {
                          'from': from,
                          'to': to,
                        }),
                      );
                    }
                  } catch (e) {
                    if (mounted) message(this.context, e.toString());
                  }
                },
              ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (widget.onModeChanged == null)
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Lịch ăn')),
                      ButtonSegment(value: true, label: Text('Công thức')),
                    ],
                    selected: {cookbook},
                    onSelectionChanged: (v) => switchMode(v.first),
                  ),
                if (widget.onModeChanged != null)
                  Text(
                    cookbook ? '${all.length} công thức' : 'Lịch ăn',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                FilledButton.icon(
                  onPressed: () => cookbook ? recipeForm(foods) : plan(foods),
                  icon: const Icon(Icons.add),
                  label: Text(cookbook ? 'Viết công thức' : 'Lên lịch'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            cookbook
                ? recipes(suggestions ? suggested : all, foods)
                : schedule(meals, foods),
          ],
        );
      }),
    ],
  );
}
