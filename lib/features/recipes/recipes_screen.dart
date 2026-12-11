import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_components.dart';
import '../auth/state/auth_provider.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  static const _foodChoices = [
    'Cà chua',
    'Hành lá',
    'Thịt heo',
    'Trứng',
    'Gạo'
  ];
  static const _unitChoices = ['g', 'kg', 'ml', 'l', 'hộp', 'cái'];
  final _search = TextEditingController();
  String _filter = 'Tất cả';
  final Set<String> _favorites = {'canh-chua'};
  final List<_RecipeData> _recipes = [
    _RecipeData('canh-chua', 'Canh chua cá', 'Món canh thanh mát cho cả nhà'),
    _RecipeData('trung-ca', 'Trứng sốt cà chua', 'Nhanh gọn, dễ làm'),
    _RecipeData('rau-xao', 'Rau củ xào', 'Tận dụng rau củ còn trong tủ'),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canManage = context.watch<AuthProvider>().isGroupLeader;
    final query = _search.text.trim().toLowerCase();
    final visibleRecipes = _recipes.where((recipe) {
      final matchesName = recipe.name.toLowerCase().contains(query);
      final matchesFavorite =
          _filter != 'Yêu thích' || _favorites.contains(recipe.id);
      return matchesName && matchesFavorite;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
                child: Text('Công thức',
                    style: Theme.of(context).textTheme.headlineSmall)),
            if (canManage)
              IconButton.filled(
                tooltip: 'Thêm công thức',
                onPressed: () => _editRecipe(context),
                icon: const Icon(Icons.add),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Tìm công thức',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final filter in ['Tất cả', 'Yêu thích'])
              ChoiceChip(
                label: Text(filter),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (visibleRecipes.isEmpty)
          const SurfaceCard(child: Text('Chưa có công thức phù hợp.')),
        for (final recipe in visibleRecipes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SurfaceCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.restaurant_menu)),
                title: Text(recipe.name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(recipe.description,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  tooltip: 'Yêu thích',
                  onPressed: () => setState(() => _toggleFavorite(recipe.id)),
                  icon: Icon(
                    _favorites.contains(recipe.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: AppColors.red,
                  ),
                ),
                onTap: () => _openRecipe(recipe),
              ),
            ),
          ),
      ],
    );
  }

  void _toggleFavorite(String recipeId) {
    if (!_favorites.add(recipeId)) _favorites.remove(recipeId);
  }

  Future<void> _openRecipe(_RecipeData recipe) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => _RecipeDetailScreen(
        recipe: recipe,
        isFavorite: _favorites.contains(recipe.id),
        onFavorite: () => setState(() => _toggleFavorite(recipe.id)),
        onEdit: context.read<AuthProvider>().isGroupLeader
            ? () => _editRecipe(context, recipe)
            : null,
        onDelete: context.read<AuthProvider>().isGroupLeader
            ? () => _deleteRecipe(recipe)
            : null,
      ),
    ));
  }

  Future<void> _editRecipe(BuildContext context, [_RecipeData? recipe]) async {
    final nameController = TextEditingController(text: recipe?.name ?? '');
    final descriptionController =
        TextEditingController(text: recipe?.description ?? '');
    final methodController = TextEditingController(text: recipe?.method ?? '');
    final ingredientNames = <TextEditingController>[
      TextEditingController(
        text: recipe != null && recipe.ingredients.isNotEmpty
            ? _foodChoices.firstWhere(
                (food) => recipe.ingredients.first.startsWith(food),
                orElse: () => _foodChoices.first,
              )
            : _foodChoices.first,
      ),
    ];
    final ingredientQuantities = <TextEditingController>[
      TextEditingController(text: '1'),
    ];
    final ingredientUnits = <TextEditingController>[
      TextEditingController(text: 'kg'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 22, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(recipe == null ? 'Thêm công thức' : 'Sửa công thức',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 14),
                TextField(
                    controller: nameController,
                    decoration:
                        const InputDecoration(labelText: 'Tên công thức')),
                const SizedBox(height: 10),
                TextField(
                    controller: descriptionController,
                    decoration: const InputDecoration(labelText: 'Mô tả')),
                const SizedBox(height: 14),
                const Text('Nguyên liệu',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                for (var index = 0; index < ingredientNames.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Expanded(
                        flex: 5,
                        child: DropdownButtonFormField<String>(
                          initialValue:
                              _foodChoices.contains(ingredientNames[index].text)
                                  ? ingredientNames[index].text
                                  : _foodChoices.first,
                          decoration: InputDecoration(
                              labelText: 'Thực phẩm ${index + 1}'),
                          items: _foodChoices
                              .map((food) => DropdownMenuItem(
                                  value: food, child: Text(food)))
                              .toList(),
                          onChanged: (food) {
                            if (food != null)
                              ingredientNames[index].text = food;
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: ingredientQuantities[index],
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(labelText: 'SL'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<String>(
                          initialValue:
                              _unitChoices.contains(ingredientUnits[index].text)
                                  ? ingredientUnits[index].text
                                  : _unitChoices[1],
                          decoration:
                              const InputDecoration(labelText: 'Đơn vị'),
                          items: _unitChoices
                              .map((unit) => DropdownMenuItem(
                                  value: unit, child: Text(unit)))
                              .toList(),
                          onChanged: (unit) {
                            if (unit != null)
                              ingredientUnits[index].text = unit;
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: 'Xóa nguyên liệu',
                        onPressed: ingredientNames.length == 1
                            ? null
                            : () => setSheetState(() {
                                  ingredientNames.removeAt(index).dispose();
                                  ingredientQuantities
                                      .removeAt(index)
                                      .dispose();
                                  ingredientUnits.removeAt(index).dispose();
                                }),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ]),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setSheetState(() {
                      ingredientNames
                          .add(TextEditingController(text: _foodChoices.first));
                      ingredientQuantities
                          .add(TextEditingController(text: '1'));
                      ingredientUnits.add(TextEditingController(text: 'kg'));
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm nguyên liệu'),
                  ),
                ),
                const SizedBox(height: 6),
                const Text('Cách làm',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Row(children: [
                  IconButton(
                      onPressed: () =>
                          _insertFormatting(methodController, '**'),
                      icon: const Icon(Icons.format_bold)),
                  IconButton(
                      onPressed: () =>
                          _insertFormatting(methodController, '- '),
                      icon: const Icon(Icons.format_list_bulleted))
                ]),
                TextField(
                    controller: methodController,
                    minLines: 4,
                    maxLines: 7,
                    decoration: const InputDecoration(
                        hintText: 'Mô tả từng bước nấu ăn')),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) return;
                    final updated = _RecipeData(
                      recipe?.id ??
                          DateTime.now().microsecondsSinceEpoch.toString(),
                      name,
                      descriptionController.text.trim(),
                      ingredients: ingredientNames
                          .asMap()
                          .entries
                          .map((entry) {
                            final index = entry.key;
                            final name = entry.value.text.trim();
                            if (name.isEmpty) return '';
                            final amount =
                                ingredientQuantities[index].text.trim();
                            final unit = ingredientUnits[index].text.trim();
                            return [name, amount, unit]
                                .where((part) => part.isNotEmpty)
                                .join(' ');
                          })
                          .where((value) => value.isNotEmpty)
                          .toList(),
                      method: methodController.text.trim(),
                    );
                    setState(() {
                      if (recipe == null) {
                        _recipes.add(updated);
                      } else {
                        final index =
                            _recipes.indexWhere((item) => item.id == recipe.id);
                        if (index >= 0) _recipes[index] = updated;
                      }
                    });
                    Navigator.pop(sheetContext);
                  },
                  child: const Text('Lưu'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    nameController.dispose();
    descriptionController.dispose();
    methodController.dispose();
    for (final controller in ingredientNames) {
      controller.dispose();
    }
    for (final controller in ingredientQuantities) {
      controller.dispose();
    }
    for (final controller in ingredientUnits) {
      controller.dispose();
    }
  }

  void _insertFormatting(TextEditingController controller, String marker) {
    final selection = controller.selection;
    final text = controller.text;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    controller.value = TextEditingValue(
      text: text.replaceRange(
          start, end, '$marker${text.substring(start, end)}$marker'),
      selection: TextSelection.collapsed(offset: end + marker.length * 2),
    );
  }

  Future<void> _deleteRecipe(_RecipeData recipe) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa công thức?'),
        content: Text('Bạn có chắc muốn xóa "${recipe.name}" không?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xóa')),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;
    setState(() => _recipes.removeWhere((item) => item.id == recipe.id));
    Navigator.of(context).pop();
  }
}

class _RecipeDetailScreen extends StatefulWidget {
  const _RecipeDetailScreen(
      {required this.recipe,
      required this.isFavorite,
      required this.onFavorite,
      this.onEdit,
      this.onDelete});
  final _RecipeData recipe;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  State<_RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<_RecipeDetailScreen> {
  late bool _isFavorite = widget.isFavorite;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Chi tiết công thức'),
          actions: [
            IconButton(
                onPressed: () {
                  setState(() => _isFavorite = !_isFavorite);
                  widget.onFavorite();
                },
                icon: Icon(_isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: AppColors.red))
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
                height: 160,
                decoration: BoxDecoration(
                    color: AppColors.greenLight,
                    borderRadius: BorderRadius.circular(18)),
                child: const Icon(Icons.restaurant,
                    size: 56, color: AppColors.green)),
            const SizedBox(height: 14),
            Text(widget.recipe.name,
                style: Theme.of(context).textTheme.headlineSmall),
            Text(widget.recipe.description),
            const SizedBox(height: 18),
            const Text('Nguyên liệu',
                style: TextStyle(fontWeight: FontWeight.w700)),
            for (final ingredient in widget.recipe.ingredients.isEmpty
                ? ['Cà chua · Có trong tủ', 'Hành lá · Thiếu']
                : widget.recipe.ingredients)
              ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.circle, size: 8),
                  title: Text(ingredient),
                  trailing: Text(
                      ingredient.contains('Thiếu') ? 'Thiếu' : 'Có trong tủ')),
            const SizedBox(height: 10),
            const Text('Cách làm',
                style: TextStyle(fontWeight: FontWeight.w700)),
            Text(widget.recipe.method.isEmpty
                ? '1. Sơ chế nguyên liệu.\n2. Nấu chín và nêm vừa ăn.'
                : widget.recipe.method),
            const SizedBox(height: 18),
            FilledButton.tonal(
                onPressed: () => _chooseMeal(context),
                child: const Text('Thêm vào lịch')),
            FilledButton.tonal(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'Đã thêm nguyên liệu còn thiếu vào danh sách mua'))),
                child: const Text('Thêm nguyên liệu thiếu vào danh sách mua')),
            if (widget.onEdit != null)
              OutlinedButton(
                  onPressed: widget.onEdit, child: const Text('Sửa công thức')),
            if (widget.onDelete != null)
              OutlinedButton(
                  onPressed: widget.onDelete,
                  child: const Text('Xóa công thức')),
          ],
        ),
      );

  Future<void> _chooseMeal(BuildContext context) async {
    var meal = 'Bữa tối';
    var selectedDate = DateTime.now();
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Thêm vào lịch'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: meal,
                items: const ['Bữa sáng', 'Bữa trưa', 'Bữa tối']
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) => setState(() => meal = value ?? meal),
              ),
              TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => selectedDate = picked);
                  },
                  child: Text('Ngày: ${_recipeDateLabel(selectedDate)}')),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy')),
            FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(
                          'Đã thêm vào $meal ngày ${_recipeDateLabel(selectedDate)}')));
                },
                child: const Text('Lưu')),
          ],
        ),
      ),
    );
  }
}

class _RecipeData {
  const _RecipeData(this.id, this.name, this.description,
      {this.ingredients = const [], this.method = ''});
  final String id;
  final String name;
  final String description;
  final List<String> ingredients;
  final String method;
}

String _recipeDateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
