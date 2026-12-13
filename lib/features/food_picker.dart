import 'package:flutter/material.dart';

import '../api.dart';
import '../design.dart';
import 'common.dart';
import 'photo.dart';
import 'quick_food.dart';

String foodSearchKey(String value) {
  const groups = [
    'àáạảãâầấậẩẫăằắặẳẵ',
    'èéẹẻẽêềếệểễ',
    'ìíịỉĩ',
    'òóọỏõôồốộổỗơờớợởỡ',
    'ùúụủũưừứựửữ',
    'ỳýỵỷỹ',
    'đ',
  ];
  var text = value.toLowerCase();
  for (var i = 0; i < groups.length; i++) {
    for (final letter in groups[i].split('')) {
      text = text.replaceAll(letter, 'aeiouyd'[i]);
    }
  }
  return text.trim();
}

class FoodPicker extends StatefulWidget {
  const FoodPicker({
    super.key,
    required this.api,
    required this.listId,
    required this.foods,
    required this.usedNames,
  });
  final Api api;
  final int listId;
  final List<RowData> foods;
  final Set<String> usedNames;
  @override
  State<FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends State<FoodPicker> {
  final selected = <String, TextEditingController>{};
  final search = TextEditingController();
  String category = '';
  String? error;
  bool saving = false;
  bool onlySelected = false;
  @override
  void dispose() {
    search.dispose();
    for (final input in selected.values) {
      input.dispose();
    }
    super.dispose();
  }

  void toggle(String name) {
    setState(() {
      final old = selected.remove(name);
      if (old == null) {
        selected[name] = TextEditingController(text: '1');
      } else {
        old.dispose();
      }
      error = null;
    });
  }

  Future<void> save() async {
    final tasks = <RowData>[];
    for (final entry in selected.entries) {
      final text = entry.value.text.trim().replaceAll(',', '.');
      final value = double.tryParse(text);
      if (!RegExp(r'^\d+(?:\.\d{1,3})?$').hasMatch(text) ||
          value == null ||
          value <= 0 ||
          value > 1000000000) {
        setState(() => error = 'Kiểm tra số lượng của ${entry.key}.');
        return;
      }
      tasks.add({'foodName': entry.key, 'quantity': value});
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.api.post('shopping/task', {
        'listId': widget.listId,
        'tasks': tasks,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = names(widget.foods, 'foodCategoryName');
    final query = foodSearchKey(search.text);
    final visible = widget.foods
        .where(
          (f) =>
              (category.isEmpty || f['foodCategoryName'] == category) &&
              foodSearchKey(str(f, 'name')).contains(query) &&
              (!onlySelected || selected.containsKey(f['name'])),
        )
        .toList();
    return PopScope(
      canPop: !saving,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .9,
          child: AbsorbPointer(
            absorbing: saving,
            child: Column(
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Tạo thực phẩm mới'),
                  onPressed: saving
                      ? null
                      : () async {
                          final f = await createFood(
                            context,
                            widget.api,
                            name: search.text.trim(),
                          );
                          if (f != null && mounted) {
                            setState(() {
                              widget.foods.add(f);
                              selected[f['name'] as String] =
                                  TextEditingController(text: '1');
                            });
                          }
                        },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Thêm món',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đóng',
                        onPressed: () => Navigator.pop(context, false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Tìm món, thử “ca hoi”',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Xóa tìm kiếm',
                              onPressed: () => setState(search.clear),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final name in ['', ...categories])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(name.isEmpty ? 'Tất cả' : name),
                            selected: category == name,
                            onSelected: (_) => setState(() => category = name),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${visible.length} món',
                          style: const TextStyle(color: muted),
                        ),
                      ),
                      FilterChip(
                        label: Text('Đã chọn (${selected.length})'),
                        selected: onlySelected,
                        onSelected: (v) => setState(() => onlySelected = v),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? const Center(child: Text('Chưa tìm thấy món phù hợp'))
                      : ListView.builder(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final food = visible[index];
                            final name = str(food, 'name');
                            final used = widget.usedNames.contains(name);
                            final input = selected[name];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              color: input == null ? Colors.white : softGreen,
                              child: Column(
                                children: [
                                  ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    leading: foodVisual(
                                      image: food['image'],
                                      category: str(food, 'foodCategoryName'),
                                      name: name,
                                    ),
                                    title: Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      used
                                          ? 'Đã có trong danh sách'
                                          : str(food, 'unitName'),
                                    ),
                                    trailing: used
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: muted,
                                          )
                                        : Checkbox(
                                            semanticLabel: 'Chọn $name',
                                            value: input != null,
                                            onChanged: (_) => toggle(name),
                                          ),
                                    onTap: used ? null : () => toggle(name),
                                  ),
                                  if (input != null)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        0,
                                        12,
                                        12,
                                      ),
                                      child: Row(
                                        children: [
                                          IconButton(
                                            tooltip: 'Giảm $name',
                                            onPressed: () {
                                              final current =
                                                  double.tryParse(
                                                    input.text.replaceAll(
                                                      ',',
                                                      '.',
                                                    ),
                                                  ) ??
                                                  1;
                                              if (current > 1) {
                                                setState(
                                                  () => input.text = amount(
                                                    current - 1,
                                                  ),
                                                );
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.remove_circle_outline,
                                            ),
                                          ),
                                          Expanded(
                                            child: TextField(
                                              key: ValueKey('quantity-$name'),
                                              controller: input,
                                              keyboardType:
                                                  const TextInputType.numberWithOptions(
                                                    decimal: true,
                                                  ),
                                              decoration: InputDecoration(
                                                labelText: 'Số lượng $name',
                                                suffixText: str(
                                                  food,
                                                  'unitName',
                                                ),
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Tăng $name',
                                            onPressed: () => setState(() {
                                              input.text = amount(
                                                (double.tryParse(
                                                          input.text.replaceAll(
                                                            ',',
                                                            '.',
                                                          ),
                                                        ) ??
                                                        0) +
                                                    1,
                                              );
                                            }),
                                            icon: const Icon(
                                              Icons.add_circle_outline,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: paper,
                    border: Border(top: BorderSide(color: line)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        FilledButton.icon(
                          onPressed: selected.isEmpty || saving ? null : save,
                          icon: saving
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_shopping_cart),
                          label: Text(
                            saving
                                ? 'Đang thêm…'
                                : 'Thêm ${selected.length} món',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
