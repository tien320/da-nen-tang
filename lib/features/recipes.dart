import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'recipe_editor.dart';

Widget recipeImage(RowData recipe, {double height = 160}) {
  final images = recipe['images'] as List? ?? [];
  final url = images.isEmpty ? null : images.first['url'] as String?;
  Widget fallback() => Container(
    height: height,
    color: softGreen,
    alignment: Alignment.center,
    child: const Icon(Icons.restaurant, size: 48, color: forest),
  );
  return ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: url == null
        ? fallback()
        : Image.network(
            url,
            webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            semanticLabel:
                images.first['alt_text'] as String? ?? str(recipe, 'name'),
            errorBuilder: (_, _, _) => fallback(),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : fallback(),
          ),
  );
}

class CookbookPage extends StatefulWidget {
  const CookbookPage({super.key, required this.api, required this.openMeals});
  final Api api;
  final VoidCallback openMeals;
  @override
  State<CookbookPage> createState() => _CookbookState();
}

class _CookbookState extends LoadedPage<CookbookPage, List<List<RowData>>> {
  int displayCount = 12;
  String search = '';
  int? category;
  bool readyOnly = false, favorite = false, suggestions = false;
  @override
  Future<List<List<RowData>>> fetch() => Future.wait(
    [
      'recipe',
      'recipe/categories',
      'food',
      'food/unit',
    ].map((p) async => rows(await widget.api.get(p))),
  );
  Future<void> edit(
    List<RowData> foods,
    List<RowData> categories,
    List<RowData> units, [
    RowData? recipe,
  ]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeEditor(
          api: widget.api,
          foods: foods,
          categories: categories,
          units: units,
          recipe: recipe,
        ),
      ),
    );
    if (changed == true) reload();
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    'Công thức',
    showHeader: false,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Công thức nấu ăn',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          IconButton(
            tooltip: 'Lịch sử nấu',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CookingHistoryPage(api: widget.api),
                ),
              );
              reload();
            },
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      const SizedBox(height: 12),
      ready((bundle) {
        final [all, categories, foods, units] = bundle;
        final items = all
            .where(
              (r) => [
                r['name'],
                ...(r['ingredients'] as List? ?? []),
              ].join(' ').toLowerCase().contains(search.trim().toLowerCase()),
            )
            .where((r) => !favorite || r['favorite'] == true)
            .where((r) => !readyOnly || r['canCook'] == true)
            .where(
              (r) =>
                  !suggestions ||
                  ((r['presentCount'] ?? r['availableCount'] ?? 0) as num) > 0,
            )
            .where(
              (r) =>
                  category == null ||
                  (r['categories'] as List? ?? []).any(
                    (c) => c['id'] == category,
                  ),
            )
            .toList();
        if (suggestions) {
          items.sort(
            (a, b) => (a['expiryPriority'] ?? '9999').toString().compareTo(
              (b['expiryPriority'] ?? '9999').toString(),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchBox(
              'Tìm món hoặc nguyên liệu',
              (v) => setState(() => search = v),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Tất cả'),
                      selected: category == null,
                      onSelected: (_) => setState(() => category = null),
                    ),
                  ),
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(str(c, 'name')),
                        selected: category == c['id'],
                        onSelected: (_) =>
                            setState(() => category = c['id'] as int),
                      ),
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Đủ nguyên liệu'),
                  selected: readyOnly,
                  onSelected: (v) => setState(() => readyOnly = v),
                ),
                FilterChip(
                  label: const Text('Yêu thích'),
                  selected: favorite,
                  onSelected: (v) => setState(() => favorite = v),
                ),
                FilterChip(
                  label: const Text('Gợi ý từ tủ lạnh'),
                  selected: suggestions,
                  onSelected: (v) => setState(() => suggestions = v),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${items.length} công thức'),
                FilledButton.icon(
                  onPressed: () => edit(foods, categories, units),
                  icon: const Icon(Icons.add),
                  label: const Text('Viết công thức'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const EmptyPanel(
                icon: Icons.menu_book_outlined,
                title: 'Chưa có công thức phù hợp',
              ),
            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth >= 700
                    ? 3
                    : box.maxWidth >= 500
                    ? 2
                    : 1;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final r in items.take(displayCount))
                      SizedBox(
                        width: (box.maxWidth - (columns - 1) * 12) / columns,
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RecipeDetailPage(
                                    api: widget.api,
                                    recipeId: r['id'] as int,
                                    openMeals: widget.openMeals,
                                    edit: () =>
                                        edit(foods, categories, units, r),
                                  ),
                                ),
                              );
                              reload();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  recipeImage(r),
                                  const SizedBox(height: 10),
                                  Text(
                                    str(r, 'name'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${r['availableCount']}/${r['ingredientCount']} nguyên liệu sẵn có',
                                    style: const TextStyle(color: muted),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      if (r['prepMinutes'] != null &&
                                          r['cookMinutes'] != null)
                                        Text(
                                          '${(r['prepMinutes'] as num) + (r['cookMinutes'] as num)} phút',
                                        ),
                                      if (r['servings'] != null)
                                        Text('${r['servings']} người'),
                                      if (r['favorite'] == true)
                                        const Icon(
                                          Icons.favorite,
                                          color: Colors.red,
                                          size: 18,
                                        ),
                                    ],
                                  ),
                                  if (r['difficulty'] != null)
                                    Text(
                                      {
                                            'easy': 'Dễ',
                                            'medium': 'Vừa',
                                            'hard': 'Khó',
                                          }[r['difficulty']] ??
                                          '',
                                    ),
                                  Text(
                                    r['canCook'] == true
                                        ? 'Có thể nấu ngay'
                                        : r['quantified'] == true
                                        ? 'Xem nguyên liệu còn thiếu'
                                        : 'Chưa có định lượng',
                                    style: const TextStyle(
                                      color: forest,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (items.length > displayCount)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: OutlinedButton(
                  onPressed: () => setState(() => displayCount += 12),
                  child: const Text('Xem thêm món'),
                ),
              ),
          ],
        );
      }),
    ],
  );
}

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({
    super.key,
    required this.api,
    required this.recipeId,
    required this.openMeals,
    this.edit,
    this.mealId,
    this.initialServings,
    this.initialCompleted = false,
  });
  final Api api;
  final int recipeId;
  final int? mealId, initialServings;
  final bool initialCompleted;
  final VoidCallback openMeals;
  final Future<void> Function()? edit;
  @override
  State<RecipeDetailPage> createState() => _RecipeDetailState();
}

class _RecipeDetailState extends LoadedPage<RecipeDetailPage, RowData> {
  int? servings;
  bool mealCompleted = false;
  @override
  void initState() {
    super.initState();
    servings = widget.initialServings;
    mealCompleted = widget.initialCompleted;
  }

  int? cookingId;
  int currentStep = 0;
  String? operationKey;
  Timer? timer;
  int seconds = 0;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Future<RowData> fetch() async => Map<String, dynamic>.from(
    await widget.api.get(
      'recipe/${widget.recipeId}',
      servings == null ? null : {'servings': '$servings'},
    ),
  );
  Future<void> favorite(RowData r) => change(
    () => r['favorite'] == true
        ? widget.api.delete('recipe/${widget.recipeId}/favorite')
        : widget.api.put('recipe/${widget.recipeId}/favorite'),
  );
  Future<void> shopping(RowData r) async {
    await change(() async {
      final lists = rows(await widget.api.get('shopping'));
      if (!mounted) return;
      int? target;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Mua nguyên liệu thiếu'),
            content: DropdownButtonFormField<int>(
              initialValue: 0,
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Tạo danh sách mới'),
                ),
                for (final l in lists)
                  DropdownMenuItem(
                    value: l['id'] as int,
                    child: Text(
                      str(l, 'name'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setLocal(() => target = v == 0 ? null : v),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Đóng'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Thêm'),
              ),
            ],
          ),
        ),
      );
      if (proceed != true) return;
      final result = await widget.api.post(
        'recipe/${widget.recipeId}/shopping',
        {'servings': servings ?? r['servings'], 'listId': ?target},
      );
      if (mounted) {
        message(
          context,
          result['added'] == 0
              ? 'Bạn đã có đủ nguyên liệu.'
              : 'Đã thêm vào danh sách đi chợ.',
        );
      }
    });
  }

  Future<void> schedule(RowData r) async {
    final done = await editEntry(
      context,
      'Lên lịch bữa ăn',
      [
        EntryField(
          'timestamp',
          'Ngày ăn',
          type: FieldType.day,
          value: isoDay(DateTime.now()),
        ),
        const EntryField(
          'name',
          'Bữa ăn',
          type: FieldType.select,
          options: ['sáng', 'trưa', 'tối'],
          value: 'tối',
        ),
      ],
      (v) async {
        await widget.api.post('meal', {
          ...v,
          'recipeId': widget.recipeId,
          'dishName': r['name'],
        });
      },
    );
    if (done && mounted) {
      Navigator.pop(context);
      widget.openMeals();
    }
  }

  Future<void> start(RowData r) => change(() async {
    operationKey ??=
        'cook-${DateTime.now().microsecondsSinceEpoch}-${widget.recipeId}';
    final c = await widget.api.post(
      widget.mealId == null ? 'cooking' : 'meal/${widget.mealId}/cook',
      {
        'recipeId': widget.recipeId,
        'servings': servings ?? r['servings'],
        'idempotencyKey': operationKey,
      },
    );
    if (mounted) {
      setState(() {
        mealCompleted = c['status'] == 'completed';
        cookingId = mealCompleted ? null : c['id'] as int;
      });
    }
  });
  Future<void> complete() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hoàn thành món ăn?'),
        content: const Text(
          'Nguyên liệu sẽ được trừ khỏi tủ và ghi vào báo cáo tiêu thụ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Chưa xong'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (approved == true) {
      await change(() async {
        await widget.api.post('cooking/$cookingId/complete');
        timer?.cancel();
        if (mounted) {
          setState(() {
            cookingId = null;
            if (widget.mealId != null) mealCompleted = true;
            operationKey = null;
            seconds = 0;
          });
          message(context, 'Đã cập nhật tủ lạnh và báo cáo.');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chi tiết món ăn')),
    body: FeatureBody(
      'Công thức',
      showHeader: false,
      children: [
        ready((r) {
          final steps = (r['steps'] as List? ?? []).cast<Map>();
          final fallback = str(r, 'htmlContent')
              .replaceAll(RegExp(r'<[^>]*>'), ' ')
              .split('\n')
              .where((s) => s.trim().isNotEmpty)
              .map((s) => {'instruction': s})
              .toList();
          final instructions = steps.isEmpty ? fallback : steps;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              recipeImage(r, height: 230),
              const SizedBox(height: 14),
              Text(
                str(r, 'name'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(str(r, 'description')),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => favorite(r),
                    icon: Icon(
                      r['favorite'] == true
                          ? Icons.favorite
                          : Icons.favorite_border,
                    ),
                    label: const Text('Yêu thích'),
                  ),
                  if (widget.edit != null)
                    TextButton.icon(
                      onPressed: cookingId != null
                          ? null
                          : () async {
                              await widget.edit!();
                              reload();
                            },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Sửa'),
                    ),
                  TextButton.icon(
                    onPressed: cookingId != null
                        ? null
                        : () async {
                            if (await confirmDelete(
                                  this.context,
                                  str(r, 'name'),
                                ) &&
                                mounted) {
                              await change(() async {
                                await widget.api.delete('recipe', {
                                  'recipeId': widget.recipeId,
                                });
                                if (mounted) Navigator.pop(this.context);
                              });
                            }
                          },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Xóa'),
                  ),
                ],
              ),
              Text(
                'Chuẩn bị: ${r['prepMinutes'] ?? '—'} phút · Nấu: ${r['cookMinutes'] ?? '—'} phút',
              ),
              Row(
                children: [
                  const Text('Khẩu phần'),
                  IconButton(
                    tooltip: 'Giảm khẩu phần',
                    onPressed: cookingId != null
                        ? null
                        : () {
                            final n = servings ?? (r['servings'] as int? ?? 1);
                            if (n > 1) {
                              setState(() => servings = n - 1);
                              reload();
                            }
                          },
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('${servings ?? r['servings'] ?? '—'} người'),
                  IconButton(
                    tooltip: 'Tăng khẩu phần',
                    onPressed: cookingId != null
                        ? null
                        : () {
                            final n = servings ?? (r['servings'] as int? ?? 1);
                            if (n < 100) {
                              setState(() => servings = n + 1);
                              reload();
                            }
                          },
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              const SectionTitle('Nguyên liệu'),
              for (final i in (r['ingredientDetails'] as List? ?? []))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    i['status'] == 'enough'
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: i['status'] == 'enough' ? forest : warmAmber,
                  ),
                  title: Text(
                    '${i['foodName']} · ${i['quantity'] ?? 'Chưa định lượng'} ${i['unitName'] ?? ''}',
                  ),
                  subtitle: Text(
                    i['status'] == 'expired'
                        ? 'Trong tủ đã hết hạn'
                        : i['status'] == 'unknown'
                        ? 'Cần bổ sung định lượng hoặc đơn vị tương thích'
                        : 'Có ${i['availableQuantity']} ${i['stockUnit']} · thiếu ${i['missingQuantity']} ${i['stockUnit']}',
                  ),
                ),
              if (r['quantified'] != true)
                const Text(
                  'Bổ sung khẩu phần và định lượng để tính nguyên liệu, mua phần thiếu và trừ kho.',
                ),
              const SectionTitle('Cách làm'),
              for (int i = 0; i < instructions.length; i++)
                Card(
                  color: cookingId != null && i == currentStep
                      ? softGreen
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Bước ${i + 1}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          instructions[i]['instruction'].toString(),
                          style: const TextStyle(height: 1.5),
                        ),
                        if (cookingId != null)
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    setState(() => currentStep = i),
                                child: const Text('Đang làm bước này'),
                              ),
                              if (instructions[i]['timer_seconds'] != null)
                                TextButton.icon(
                                  onPressed: () {
                                    timer?.cancel();
                                    setState(
                                      () => seconds =
                                          (instructions[i]['timer_seconds']
                                                  as num)
                                              .toInt(),
                                    );
                                    timer = Timer.periodic(
                                      const Duration(seconds: 1),
                                      (t) {
                                        if (!mounted || seconds <= 1) {
                                          t.cancel();
                                          if (mounted) {
                                            setState(() => seconds = 0);
                                            message(
                                              context,
                                              'Đã hết thời gian của bước nấu.',
                                            );
                                          }
                                        } else {
                                          setState(() => seconds--);
                                        }
                                      },
                                    );
                                  },
                                  icon: const Icon(Icons.timer_outlined),
                                  label: const Text('Hẹn giờ'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              if (seconds > 0)
                Text(
                  'Còn ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy || cookingId != null
                        ? null
                        : () => schedule(r),
                    icon: const Icon(Icons.event_available),
                    label: const Text('Lên lịch món này'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy || r['quantified'] != true
                        ? null
                        : () => shopping(r),
                    icon: const Icon(Icons.shopping_basket_outlined),
                    label: const Text('Mua phần thiếu'),
                  ),
                  FilledButton.icon(
                    onPressed: busy || mealCompleted || r['quantified'] != true
                        ? null
                        : cookingId == null
                        ? () => start(r)
                        : complete,
                    icon: Icon(
                      cookingId == null ? Icons.play_arrow : Icons.done,
                    ),
                    label: Text(
                      mealCompleted
                          ? 'Bữa ăn đã nấu'
                          : cookingId == null
                          ? 'Bắt đầu nấu'
                          : 'Đã nấu xong',
                    ),
                  ),
                ],
              ),
              if (cookingId != null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => change(() async {
                          await widget.api.post('cooking/$cookingId/cancel');
                          timer?.cancel();
                          if (mounted) {
                            setState(() {
                              cookingId = null;
                              operationKey = null;
                              seconds = 0;
                            });
                          }
                        }),
                  child: const Text('Hủy lần nấu'),
                ),
              for (final image in (r['images'] as List? ?? []))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Ảnh: ${image['attribution'] ?? ''}',
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ),
            ],
          );
        }),
      ],
    ),
  );
}

class CookingHistoryPage extends StatefulWidget {
  const CookingHistoryPage({super.key, required this.api});
  final Api api;
  @override
  State<CookingHistoryPage> createState() => _HistoryState();
}

class _HistoryState extends LoadedPage<CookingHistoryPage, List<RowData>> {
  @override
  Future<List<RowData>> fetch() async => rows(await widget.api.get('cooking'));
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lịch sử nấu')),
    body: FeatureBody(
      'Lịch sử',
      children: [
        ready(
          (items) => Column(
            children: [
              if (items.isEmpty)
                const EmptyPanel(icon: Icons.history, title: 'Chưa có lần nấu'),
              for (final c in items)
                Card(
                  child: ListTile(
                    title: Text(str(c, 'recipe_name')),
                    subtitle: Text(
                      '${c['servings']} người · ${{'started': 'Đang nấu', 'completed': 'Đã nấu', 'cancelled': 'Đã hủy'}[c['status']]}',
                    ),
                    trailing: c['status'] != 'started'
                        ? null
                        : PopupMenuButton<String>(
                            onSelected: (action) async {
                              final yes = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(
                                    action == 'complete'
                                        ? 'Xác nhận trừ nguyên liệu?'
                                        : 'Hủy lần nấu?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Đóng'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Xác nhận'),
                                    ),
                                  ],
                                ),
                              );
                              if (yes == true) {
                                await change(
                                  () => widget.api.post(
                                    'cooking/${c['id']}/$action',
                                  ),
                                );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'complete',
                                child: Text('Đã nấu xong'),
                              ),
                              PopupMenuItem(
                                value: 'cancel',
                                child: Text('Hủy'),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
