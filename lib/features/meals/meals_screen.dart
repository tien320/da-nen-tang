import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_theme.dart';
import '../auth/state/auth_provider.dart';
import '../../features/grocery/data/grocery_models.dart';
import '../../features/grocery/state/grocery_provider.dart';
import '../../shared/widgets/app_components.dart';

class MealsScreen extends StatefulWidget {
  const MealsScreen({super.key});

  @override
  State<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends State<MealsScreen> {
  bool _weekView = true;
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Consumer<GroceryProvider>(
      builder: (context, grocery, _) {
        final canManage = context.watch<AuthProvider>().isGroupLeader;
        return RefreshIndicator(
          onRefresh: () async {
            await grocery.loadMeals();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lịch bữa ăn',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        const Text(
                          'Lên kế hoạch bữa ăn cho gia đình',
                          style:
                              TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (canManage)
                    IconButton.filled(
                      tooltip: 'Cập nhật bữa ăn',
                      onPressed: grocery.updatingMeal
                          ? null
                          : () => _editMeal(context, grocery),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Ngày')),
                  ButtonSegment(value: true, label: Text('Tuần')),
                ],
                selected: {_weekView},
                onSelectionChanged: (value) =>
                    setState(() => _weekView = value.first),
              ),
              const SizedBox(height: 10),
              if (_weekView)
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var index = 0; index < 7; index++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('${[
                              'T2',
                              'T3',
                              'T4',
                              'T5',
                              'T6',
                              'T7',
                              'CN'
                            ][index]} ${DateTime.now().subtract(Duration(days: DateTime.now().weekday - 1)).add(Duration(days: index)).day}'),
                            selected: DateUtils.isSameDay(
                                _selectedDate,
                                DateTime.now()
                                    .subtract(Duration(
                                        days: DateTime.now().weekday - 1))
                                    .add(Duration(days: index))),
                            onSelected: (_) => setState(() => _selectedDate =
                                DateTime.now()
                                    .subtract(Duration(
                                        days: DateTime.now().weekday - 1))
                                    .add(Duration(days: index))),
                          ),
                        ),
                    ],
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: () async {
                    final day = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate:
                            DateTime.now().add(const Duration(days: 365)));
                    if (day != null) setState(() => _selectedDate = day);
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text('Ngày ${_formatDate(_selectedDate)}'),
                ),
              const SizedBox(height: 12),
              SectionHeading(
                title: 'Kế hoạch bữa ăn',
                actionLabel: '${grocery.mealPlans.length} bữa',
                onAction: canManage ? () => _editMeal(context, grocery) : null,
              ),
              const SizedBox(height: 8),
              if (grocery.loadingMeals && grocery.mealPlans.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (grocery.mealsError != null && grocery.mealPlans.isEmpty)
                _ErrorPanel(
                  message: grocery.mealsError!,
                  onRetry: grocery.loadMeals,
                )
              else
                for (final mealType in ['Bữa sáng', 'Bữa trưa', 'Bữa tối']) ...[
                  SectionHeading(
                      title: mealType,
                      actionLabel: canManage ? '＋ Thêm' : null,
                      onAction: canManage
                          ? () =>
                              _editMeal(context, grocery, mealType: mealType)
                          : null),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        for (final meal in grocery.mealPlans.where((plan) =>
                            _matchesType(plan.mealType, mealType) &&
                            _matchesDay(plan.dateLabel, _selectedDate)))
                          _MealTile(
                            meal: meal,
                            onEdit: canManage
                                ? () =>
                                    _editMeal(context, grocery, existing: meal)
                                : null,
                            onDelete: canManage
                                ? () => _deleteMeal(context, grocery, meal)
                                : null,
                          ),
                        if (!grocery.mealPlans.any((plan) =>
                            _matchesType(plan.mealType, mealType) &&
                            _matchesDay(plan.dateLabel, _selectedDate)))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(children: [
                              Expanded(
                                  child: Text(
                                      'Chưa có món cho ${mealType.toLowerCase()}')),
                              if (canManage)
                                TextButton(
                                    onPressed: () => _editMeal(context, grocery,
                                        mealType: mealType),
                                    child: const Text('Thêm'))
                            ]),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              if (grocery.mealsError != null &&
                  grocery.mealPlans.isNotEmpty) ...[
                const SizedBox(height: 10),
                _ErrorPanel(
                  message: grocery.mealsError!,
                  onRetry: grocery.loadMeals,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _editMeal(
    BuildContext context,
    GroceryProvider grocery, {
    String mealType = 'Bữa sáng',
    MealPlan? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final dishOptions = <String>{
      ...grocery.recipes
          .map((recipe) => recipe.name)
          .where((name) => name.isNotEmpty),
      'Canh chua cá',
      'Trứng sốt cà chua',
      'Rau củ xào',
      if (existing != null) existing.title,
    }.toList();
    var selectedDish = existing?.title ?? dishOptions.first;
    var date = existing == null
        ? _selectedDate
        : DateTime.tryParse(existing.dateLabel) ?? _selectedDate;
    var selectedMealType = mealType;
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            22,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    existing == null
                        ? 'Thêm món vào bữa ăn'
                        : 'Sửa món trong bữa ăn',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  initialValue: selectedDish,
                  decoration: const InputDecoration(
                    labelText: 'Chọn món ăn',
                    prefixIcon: Icon(Icons.restaurant_menu_rounded),
                  ),
                  items: dishOptions
                      .map((dish) => DropdownMenuItem(
                            value: dish,
                            child: Text(dish, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (value) =>
                      setSheetState(() => selectedDish = value ?? selectedDish),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedMealType,
                  decoration: const InputDecoration(
                    labelText: 'Bữa ăn',
                    prefixIcon: Icon(Icons.schedule_rounded),
                  ),
                  items: const ['Bữa sáng', 'Bữa trưa', 'Bữa tối', 'Ăn nhẹ']
                      .map((type) => DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          ))
                      .toList(),
                  onChanged: (value) => setSheetState(
                      () => selectedMealType = value ?? selectedMealType),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(
                        const Duration(days: 365),
                      ),
                    );
                    if (picked != null) {
                      setSheetState(() => date = picked);
                    }
                  },
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text('Ngày: ${_formatDate(date)}'),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setSheetState(() => submitting = true);
                          try {
                            if (existing == null) {
                              await grocery.createMealPlan(
                                title: selectedDish,
                                date: _formatDateIso(date),
                                mealType: selectedMealType,
                              );
                            } else {
                              await grocery.updateMealPlan(
                                mealId: existing.id,
                                title: selectedDish,
                                date: _formatDateIso(date),
                                mealType: selectedMealType,
                              );
                            }
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          } catch (error) {
                            if (sheetContext.mounted) {
                              _showMessage(
                                sheetContext,
                                _errorMessage(error),
                              );
                            }
                          } finally {
                            if (sheetContext.mounted) {
                              setSheetState(() => submitting = false);
                            }
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Lưu kế hoạch'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteMeal(
      BuildContext context, GroceryProvider grocery, MealPlan meal) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa món khỏi lịch?'),
        content: Text('Bạn có chắc muốn xóa "${meal.title}" không?'),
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
    if (shouldDelete != true || !context.mounted) return;
    try {
      await grocery.deleteMealPlan(meal.id);
    } catch (error) {
      if (context.mounted) _showMessage(context, _errorMessage(error));
    }
  }
}

class _MealTile extends StatelessWidget {
  const _MealTile({required this.meal, this.onEdit, this.onDelete});

  final MealPlan meal;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.yellowLight,
              borderRadius: BorderRadius.circular(13),
            ),
            child:
                const Icon(Icons.restaurant_rounded, color: AppColors.yellow),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meal.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  [meal.mealType, meal.dateLabel]
                      .where((value) => value.isNotEmpty)
                      .join(' · '),
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          if (onEdit != null || onDelete != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') onEdit?.call();
                if (value == 'delete') onDelete?.call();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Sửa')),
                PopupMenuItem(value: 'delete', child: Text('Xóa')),
              ],
            ),
        ],
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        children: [
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.red, fontSize: 12)),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _formatDateIso(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

bool _matchesType(String value, String mealType) {
  final normalized = value.toLowerCase();
  return switch (mealType) {
    'Bữa sáng' => normalized.contains('sáng') ||
        normalized.contains('morning') ||
        normalized.contains('breakfast'),
    'Bữa trưa' => normalized.contains('trưa') || normalized.contains('lunch'),
    'Bữa tối' => normalized.contains('tối') ||
        normalized.contains('dinner') ||
        normalized.contains('evening'),
    _ => normalized == mealType.toLowerCase(),
  };
}

bool _matchesDay(String label, DateTime selectedDate) {
  final parsed = DateTime.tryParse(label);
  if (parsed != null) return DateUtils.isSameDay(parsed, selectedDate);
  final parts = label.split('/');
  if (parts.length == 3) {
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day != null && month != null && year != null) {
      return day == selectedDate.day &&
          month == selectedDate.month &&
          year == selectedDate.year;
    }
  }
  return true;
}

String _errorMessage(Object error) =>
    error.toString().replaceFirst('Exception: ', '');

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
