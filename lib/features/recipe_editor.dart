import 'quick_food.dart';

import 'package:flutter/material.dart';

import '../api.dart';
import 'common.dart';

class RecipeEditor extends StatefulWidget {
  const RecipeEditor({
    super.key,
    required this.api,
    required this.foods,
    required this.categories,
    required this.units,
    this.recipe,
  });
  final Api api;
  final List<RowData> foods, categories, units;
  final RowData? recipe;
  @override
  State<RecipeEditor> createState() => _EditorState();
}

class _EditorState extends State<RecipeEditor> {
  final form = GlobalKey<FormState>();
  final controllers = <String, TextEditingController>{};
  final removedControllers = <TextEditingController>[];
  final ingredients = <RowData>[];
  final selected = <int>{};
  bool saving = false;
  String? error;
  String difficulty = 'easy';
  @override
  void initState() {
    super.initState();
    final r = widget.recipe ?? {};
    for (final key in [
      'name',
      'description',
      'servings',
      'prepMinutes',
      'cookMinutes',
      'htmlContent',
      'image',
      'attribution',
      'timers',
    ]) {
      String value = str(r, key);
      if (key == 'timers') {
        value = (r['steps'] as List? ?? [])
            .map(
              (s) => s['timer_seconds'] == null
                  ? ''
                  : ((s['timer_seconds'] as num) / 60).toString(),
            )
            .join(',');
      }
      if (key == 'htmlContent' && (r['steps'] as List? ?? []).isNotEmpty) {
        value = (r['steps'] as List).map((s) => s['instruction']).join('\n');
      }
      if (key == 'image' && (r['images'] as List? ?? []).isNotEmpty) {
        value = r['images'][0]['url'];
      }
      if (key == 'attribution' && (r['images'] as List? ?? []).isNotEmpty) {
        value = r['images'][0]['attribution'] ?? '';
      }
      controllers[key] = TextEditingController(text: value);
    }
    difficulty = r['difficulty'] as String? ?? 'easy';
    selected.addAll(
      (r['categories'] as List? ?? []).map((c) => c['id'] as int),
    );
    for (final i in (r['ingredientDetails'] as List? ?? [])) {
      ingredients.add({
        'foodName': i['foodName'],
        'quantity': TextEditingController(
          text: i['quantity']?.toString() ?? '',
        ),
        'unitName': i['unitName'] ?? i['stockUnit'],
      });
    }
    if (ingredients.isEmpty) {
      for (final name in (r['ingredients'] as List? ?? [])) {
        final f = widget.foods.where((f) => f['name'] == name).firstOrNull;
        ingredients.add({
          'foodName': name,
          'quantity': TextEditingController(),
          'unitName': f?['unitName'],
        });
      }
    }
    if (ingredients.isEmpty) addIngredient();
  }

  void addIngredient() {
    final f = widget.foods
        .where((f) => !ingredients.any((i) => i['foodName'] == f['name']))
        .firstOrNull;
    ingredients.add({
      'foodName': f?['name'],
      'quantity': TextEditingController(),
      'unitName': f?['unitName'],
    });
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    for (final i in ingredients) {
      (i['quantity'] as TextEditingController).dispose();
    }
    for (final c in removedControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(
    String key,
    String label, {
    bool number = false,
    int maxLines = 1,
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controllers[key],
      decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
      maxLines: maxLines,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : maxLines > 1
          ? TextInputType.multiline
          : TextInputType.text,
      validator: (v) {
        if (!optional && (v ?? '').trim().isEmpty) {
          return 'Vui lòng nhập $label';
        }
        if (number && (v ?? '').isNotEmpty) {
          final n = int.tryParse(v!);
          if (n == null ||
              n < (key == 'servings' ? 1 : 0) ||
              n > (key == 'servings' ? 100 : 1440)) {
            return 'Giá trị ngoài phạm vi';
          }
        }
        return null;
      },
    ),
  );
  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (ingredients.isEmpty ||
          ingredients.any(
            (i) => i['foodName'] == null || i['unitName'] == null,
          )) {
        throw const FormatException(
          'Chọn thực phẩm và đơn vị cho mọi nguyên liệu.',
        );
      }
      final names = ingredients.map((i) => i['foodName']).toSet();
      if (names.length != ingredients.length) {
        throw const FormatException('Nguyên liệu bị trùng.');
      }
      final steps = controllers['htmlContent']!.text
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final v = <String, dynamic>{
        'name': controllers['name']!.text,
        'foodName': ingredients.first['foodName'],
        'description': controllers['description']!.text,
        'servings': int.parse(controllers['servings']!.text),
        'prepMinutes': int.parse(controllers['prepMinutes']!.text),
        'cookMinutes': int.parse(controllers['cookMinutes']!.text),
        'difficulty': difficulty,
        'htmlContent': steps.join('\n'),
        'steps': [
          for (int i = 0; i < steps.length; i++)
            {
              'instruction': steps[i],
              if (i < controllers['timers']!.text.split(',').length &&
                  controllers['timers']!.text.split(',')[i].trim().isNotEmpty)
                'timer_seconds':
                    ((double.tryParse(
                                  controllers['timers']!.text.split(',')[i],
                                ) ??
                                -1) *
                            60)
                        .round(),
            },
        ],
        'ingredientDetails': ingredients
            .map(
              (i) => {
                'foodName': i['foodName'],
                'quantity': (i['quantity'] as TextEditingController).text
                    .replaceAll(',', '.'),
                'unitName': i['unitName'],
              },
            )
            .toList(),
        'categoryIds': selected.toList(),
        'images': controllers['image']!.text.trim().isEmpty
            ? []
            : [
                {
                  'url': controllers['image']!.text.trim(),
                  'alt_text': controllers['name']!.text,
                  'attribution': controllers['attribution']!.text,
                },
              ],
      };
      if (widget.recipe == null) {
        await widget.api.post('recipe', v);
      } else {
        await widget.api.put('recipe', {
          'recipeId': widget.recipe!['id'],
          for (final e in v.entries)
            'new${e.key[0].toUpperCase()}${e.key.substring(1)}': e.value,
        });
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.recipe == null ? 'Viết công thức' : 'Sửa công thức'),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: saving ? null : save,
          child: Text(saving ? 'Đang lưu…' : 'Lưu công thức'),
        ),
      ),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(error!, style: const TextStyle(color: Colors.red)),
            ),
          field('name', 'Tên món'),
          field('description', 'Mô tả ngắn', maxLines: 2),
          field('servings', 'Số người', number: true),
          field('prepMinutes', 'Chuẩn bị (phút)', number: true),
          field('cookMinutes', 'Nấu (phút)', number: true),
          DropdownButtonFormField<String>(
            initialValue: difficulty,
            decoration: const InputDecoration(labelText: 'Độ khó'),
            items: const [
              DropdownMenuItem(value: 'easy', child: Text('Dễ')),
              DropdownMenuItem(value: 'medium', child: Text('Vừa')),
              DropdownMenuItem(value: 'hard', child: Text('Khó')),
            ],
            onChanged: (v) => difficulty = v!,
          ),
          const SectionTitle('Phân loại'),
          Wrap(
            spacing: 8,
            children: [
              for (final c in widget.categories)
                FilterChip(
                  label: Text(str(c, 'name')),
                  selected: selected.contains(c['id']),
                  onSelected: (v) => setState(() {
                    v ? selected.add(c['id'] as int) : selected.remove(c['id']);
                  }),
                ),
            ],
          ),
          const SectionTitle('Nguyên liệu'),
          const Text(
            'Nguyên liệu đầu tiên là nguyên liệu chính. Đơn vị trong tủ có thể khác đơn vị công thức nếu quy đổi được.',
          ),
          for (final i in ingredients)
            Card(
              key: ObjectKey(i),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Tạo thực phẩm mới'),
                      onPressed: () async {
                        final f = await createFood(context, widget.api);
                        if (f != null && mounted) {
                          setState(() {
                            widget.foods.add(f);
                            i['foodName'] = f['name'];
                            i['unitName'] = f['unitName'];
                          });
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: i['foodName'] as String?,
                      decoration: const InputDecoration(labelText: 'Thực phẩm'),
                      items: [
                        for (final f in widget.foods)
                          DropdownMenuItem(
                            value: str(f, 'name'),
                            child: Text(
                              str(f, 'name'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        i['foodName'] = v;
                        i['unitName'] = widget.foods.firstWhere(
                          (f) => f['name'] == v,
                        )['unitName'];
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: i['quantity'] as TextEditingController,
                      decoration: const InputDecoration(labelText: 'Số lượng'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        final n = double.tryParse(
                          (v ?? '').replaceAll(',', '.'),
                        );
                        return n == null || n <= 0
                            ? 'Nhập số lượng dương'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey('${identityHashCode(i)}-${i['unitName']}'),
                      isExpanded: true,
                      initialValue: i['unitName'] as String?,
                      decoration: const InputDecoration(labelText: 'Đơn vị'),
                      items: [
                        for (final u in widget.units)
                          DropdownMenuItem(
                            value: str(u, 'name'),
                            child: Text(str(u, 'name')),
                          ),
                      ],
                      onChanged: (v) => i['unitName'] = v,
                    ),
                    TextButton.icon(
                      onPressed: ingredients.length <= 1
                          ? null
                          : () => setState(() {
                              ingredients.remove(i);
                              removedControllers.add(
                                i['quantity'] as TextEditingController,
                              );
                            }),
                      icon: const Icon(Icons.remove_circle_outline),
                      label: const Text('Bỏ nguyên liệu'),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: widget.foods.isEmpty
                ? null
                : () => setState(addIngredient),
            icon: const Icon(Icons.add),
            label: const Text('Thêm nguyên liệu'),
          ),
          const SizedBox(height: 16),
          field('htmlContent', 'Cách làm, mỗi bước một dòng', maxLines: 8),
          field(
            'timers',
            'Hẹn giờ từng bước (phút, cách nhau dấu phẩy)',
            optional: true,
          ),
          field('image', 'URL ảnh món (HTTPS)', optional: true),
          field('attribution', 'Nguồn ảnh / tác giả', optional: true),
          const SizedBox(height: 30),
        ],
      ),
    ),
  );
}
