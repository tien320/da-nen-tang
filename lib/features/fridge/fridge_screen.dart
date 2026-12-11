import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_theme.dart';
import '../auth/state/auth_provider.dart';
import '../../features/grocery/data/grocery_models.dart';
import '../../features/grocery/state/grocery_provider.dart';
import '../../shared/widgets/app_components.dart';

class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key});

  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen> {
  String _query = '';
  String _category = 'Tất cả';
  bool _expiryAscending = true;
  final Set<String> _hiddenItemIds = {};
  final Map<String, FridgeItem> _itemOverrides = {};

  @override
  Widget build(BuildContext context) {
    return Consumer<GroceryProvider>(
      builder: (context, grocery, _) {
        final canManage = context.watch<AuthProvider>().isGroupLeader;
        final items = grocery.fridgeItems
            .where((item) => !_hiddenItemIds.contains(item.id))
            .map((item) => _itemOverrides[item.id] ?? item)
            .toList();
        final categories = <String>{
          'Tất cả',
          ...items
              .map((item) => item.category)
              .where((category) => category.isNotEmpty),
        }.toList();
        final visibleItems = items.where((item) {
          final matchesQuery = item.name.toLowerCase().contains(_query);
          final matchesCategory =
              _category == 'Tất cả' || item.category == _category;
          return matchesQuery && matchesCategory;
        }).toList()
          ..sort((a, b) {
            final left = a.expiryDate ?? DateTime(9999);
            final right = b.expiryDate ?? DateTime(9999);
            return _expiryAscending
                ? left.compareTo(right)
                : right.compareTo(left);
          });
        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([grocery.loadFridge(), grocery.loadFoods()]);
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
                        Text('Thực phẩm của bạn',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        const Text(
                          'Theo dõi đồ ăn và hạn sử dụng',
                          style:
                              TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (canManage)
                    IconButton.filled(
                      tooltip: 'Thêm thực phẩm',
                      onPressed: () => _showAddFood(context, grocery),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  labelText: 'Tìm trong tủ lạnh',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final category in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: _category == category,
                        onSelected: (_) => setState(() => _category = category),
                      ),
                    ),
                ]),
              ),
              Row(children: [
                const Expanded(child: Text('Sắp xếp theo hạn sử dụng')),
                IconButton(
                  tooltip:
                      _expiryAscending ? 'Gần hết hạn trước' : 'Xa hạn trước',
                  onPressed: () =>
                      setState(() => _expiryAscending = !_expiryAscending),
                  icon: Icon(_expiryAscending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded),
                ),
              ]),
              _FridgeSummary(items: visibleItems),
              const SizedBox(height: 20),
              if (grocery.loadingFridge && grocery.fridgeItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (grocery.fridgeError != null &&
                  grocery.fridgeItems.isEmpty)
                _LoadError(
                  message: grocery.fridgeError!,
                  onRetry: grocery.loadFridge,
                )
              else if (items.isEmpty)
                const _EmptyFridge()
              else if (visibleItems.isEmpty)
                const SurfaceCard(
                    child: Text('Không tìm thấy thực phẩm phù hợp.'))
              else
                ..._groupItems(visibleItems).entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeading(title: entry.key),
                        const SizedBox(height: 8),
                        SurfaceCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Column(
                            children: [
                              for (var index = 0;
                                  index < entry.value.length;
                                  index++) ...[
                                _FridgeItemTile(
                                  item: entry.value[index],
                                  onTap: () =>
                                      _showDetails(context, entry.value[index]),
                                ),
                                if (index < entry.value.length - 1)
                                  const Divider(height: 1),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              if (grocery.fridgeError != null && items.isNotEmpty)
                _LoadError(
                  message: grocery.fridgeError!,
                  onRetry: grocery.loadFridge,
                ),
              const Text(
                'Kéo xuống để cập nhật danh sách',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        );
      },
    );
  }

  Map<String, List<FridgeItem>> _groupItems(List<FridgeItem> items) {
    final grouped = <String, List<FridgeItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.location, () => []).add(item);
    }
    return grouped;
  }

  Future<void> _showDetails(BuildContext context, FridgeItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Text('Số lượng: ${item.quantity} ${item.unit}'),
              Text(
                  'Hạn dùng: ${item.expiryDate == null ? 'Chưa có' : _formatDate(item.expiryDate!)}'),
              Text('Vị trí lưu trữ: ${item.location}'),
              Text(
                  'Ghi chú: ${item.notes.isEmpty ? 'Chưa có ghi chú' : item.notes}'),
              const SizedBox(height: 14),
              const Text('Lịch sử nhập / xuất',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const ListTile(
                  dense: true,
                  leading: Icon(Icons.add_circle_outline),
                  title: Text('Nhập thực phẩm'),
                  subtitle: Text('Hôm nay')),
              const ListTile(
                  dense: true,
                  leading: Icon(Icons.remove_circle_outline),
                  title: Text('Chưa có lần xuất nào')),
              if (context.read<AuthProvider>().isGroupLeader)
                Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _showEditFood(context, item);
                          },
                          child: const Text('Sửa'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: FilledButton.tonal(
                          onPressed: () async {
                            final yes = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                        title: const Text('Xóa khỏi tủ lạnh?'),
                                        content: Text(
                                            'Xóa ${item.name} khỏi tủ lạnh?'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, false),
                                              child: const Text('Hủy')),
                                          FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: const Text('Xóa'))
                                        ]));
                            if (yes == true && context.mounted) {
                              setState(() => _hiddenItemIds.add(item.id));
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                            }
                          },
                          child: const Text('Xóa khỏi tủ lạnh'))),
                ]),
            ]),
      ),
    );
  }

  Future<void> _showEditFood(BuildContext context, FridgeItem item) async {
    final quantity = TextEditingController(text: item.quantity);
    final notes = TextEditingController(text: item.notes);
    var expiryDate =
        item.expiryDate ?? DateTime.now().add(const Duration(days: 7));
    var location = item.location;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 24, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Sửa ${item.name}',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  TextFormField(
                      controller: quantity,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: 'Số lượng (${item.unit})')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        ['Tủ lạnh', 'Ngăn đông', 'Tủ bếp'].contains(location)
                            ? location
                            : 'Tủ lạnh',
                    decoration:
                        const InputDecoration(labelText: 'Vị trí lưu trữ'),
                    items: const ['Tủ lạnh', 'Ngăn đông', 'Tủ bếp']
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => location = value ?? location),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                      controller: notes,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Ghi chú')),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                          context: context,
                          initialDate: expiryDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now()
                              .add(const Duration(days: 365 * 5)));
                      if (picked != null)
                        setSheetState(() => expiryDate = picked);
                    },
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text('Hạn sử dụng: ${_formatDate(expiryDate)}'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: () {
                        final updated = FridgeItem(
                          id: item.id,
                          name: item.name,
                          quantity: quantity.text.trim().isEmpty
                              ? item.quantity
                              : quantity.text.trim(),
                          location: location,
                          expiryDate: expiryDate,
                          unit: item.unit,
                          category: item.category,
                          notes: notes.text.trim(),
                        );
                        setState(() => _itemOverrides[item.id] = updated);
                        Navigator.pop(sheetContext);
                        _showMessage(context, 'Đã lưu thông tin chỉnh sửa');
                      },
                      child: const Text('Lưu')),
                ]),
          ),
        ),
      ),
    );
    quantity.dispose();
    notes.dispose();
  }

  Future<void> _showAddFood(
    BuildContext context,
    GroceryProvider grocery,
  ) async {
    await grocery.loadFoods();
    if (!context.mounted) return;

    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final quantityController = TextEditingController();
    final notesController = TextEditingController();
    var selectedFoodId = grocery.foods.isEmpty ? null : grocery.foods.first.id;
    var selectedUnit = grocery.foodUnits.isEmpty ? '' : grocery.foodUnits.first;
    var expiryDate = DateTime.now().add(const Duration(days: 7));
    var location = 'Tủ lạnh';
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          FoodItem? selectedFood;
          for (final food in grocery.foods) {
            if (food.id == selectedFoodId) selectedFood = food;
          }
          final foodUnit = selectedFood?.unit ?? '';
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              22,
              20,
              MediaQuery.viewInsetsOf(context).bottom + 24,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Thêm thực phẩm',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 18),
                    if (grocery.foods.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: selectedFoodId,
                        decoration: const InputDecoration(
                          labelText: 'Thực phẩm',
                          prefixIcon: Icon(Icons.restaurant_outlined),
                        ),
                        items: grocery.foods
                            .map((food) => DropdownMenuItem(
                                  value: food.id,
                                  child: Text(
                                    food.category.isEmpty
                                        ? food.name
                                        : '${food.name} · ${food.category}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (value) =>
                            setSheetState(() => selectedFoodId = value),
                      )
                    else
                      TextFormField(
                        controller: nameController,
                        decoration: InputDecoration(
                          labelText: 'Tên thực phẩm',
                          errorText: grocery.foodsError,
                          prefixIcon: const Icon(Icons.restaurant_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Vui lòng nhập tên thực phẩm'
                                : null,
                      ),
                    const SizedBox(height: 12),
                    if (foodUnit.isEmpty && grocery.foodUnits.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedUnit,
                          decoration: const InputDecoration(
                            labelText: 'Đơn vị',
                            prefixIcon: Icon(Icons.straighten_rounded),
                          ),
                          items: grocery.foodUnits
                              .map((unit) => DropdownMenuItem(
                                    value: unit,
                                    child: Text(unit),
                                  ))
                              .toList(),
                          onChanged: (value) => setSheetState(
                            () => selectedUnit = value ?? selectedUnit,
                          ),
                        ),
                      ),
                    TextFormField(
                      controller: quantityController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: foodUnit.isNotEmpty
                            ? 'Số lượng ($foodUnit)'
                            : 'Số lượng',
                        prefixIcon: const Icon(Icons.numbers_rounded),
                      ),
                      validator: (value) => value == null ||
                              double.tryParse(value) == null ||
                              double.parse(value) <= 0
                          ? 'Nhập số lượng lớn hơn 0'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: location,
                      decoration: const InputDecoration(
                        labelText: 'Vị trí lưu trữ',
                        prefixIcon: Icon(Icons.kitchen_outlined),
                      ),
                      items: const ['Tủ lạnh', 'Ngăn đông', 'Tủ bếp']
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ))
                          .toList(),
                      onChanged: (value) =>
                          setSheetState(() => location = value ?? location),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: expiryDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365 * 5),
                          ),
                        );
                        if (picked != null) {
                          setSheetState(() => expiryDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text(
                        'Hạn sử dụng: ${_formatDate(expiryDate)}',
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheetState(() => submitting = true);
                              try {
                                final foodName = selectedFood?.name ??
                                    nameController.text.trim();
                                await grocery.addFridgeItem(
                                  foodId: selectedFoodId ?? '',
                                  foodName: foodName,
                                  quantity: quantityController.text.trim(),
                                  unit: foodUnit.isNotEmpty
                                      ? foodUnit
                                      : selectedUnit,
                                  expiryDate: _formatDateIso(expiryDate),
                                  storageLocation: location,
                                );
                                final note = notesController.text.trim();
                                if (note.isNotEmpty && mounted) {
                                  for (final item
                                      in grocery.fridgeItems.reversed) {
                                    if (item.name == foodName &&
                                        item.quantity ==
                                            quantityController.text.trim() &&
                                        item.location == location) {
                                      setState(() =>
                                          _itemOverrides[item.id] = FridgeItem(
                                            id: item.id,
                                            name: item.name,
                                            quantity: item.quantity,
                                            location: item.location,
                                            expiryDate: item.expiryDate,
                                            unit: item.unit,
                                            category: item.category,
                                            notes: note,
                                          ));
                                      break;
                                    }
                                  }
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
                          : const Text('Lưu vào tủ lạnh'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameController.dispose();
    quantityController.dispose();
    notesController.dispose();
  }
}

class _FridgeSummary extends StatelessWidget {
  const _FridgeSummary({required this.items});

  final List<FridgeItem> items;

  @override
  Widget build(BuildContext context) {
    final expiringCount =
        items.where((item) => item.isExpired || item.expiresSoon).length;
    return SurfaceCard(
      child: Row(
        children: [
          const Icon(Icons.kitchen_rounded, color: AppColors.green, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Thực phẩm trong tủ',
                    style: TextStyle(color: AppColors.muted, fontSize: 12)),
                Text('${items.length} món',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          if (expiringCount > 0)
            _StatusPill(
              text: '$expiringCount sắp hết hạn',
              color: AppColors.red,
              background: AppColors.redLight,
            ),
        ],
      ),
    );
  }
}

class _FridgeItemTile extends StatelessWidget {
  const _FridgeItemTile({required this.item, required this.onTap});

  final FridgeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final expired = item.isExpired;
    final warning = item.expiresSoon;
    final dateColor = expired
        ? AppColors.red
        : warning
            ? AppColors.orange
            : item.expiryDate == null
                ? AppColors.muted
                : AppColors.green;
    final dateBackground = expired
        ? AppColors.redLight
        : warning
            ? AppColors.orangeLight
            : item.expiryDate == null
                ? AppColors.canvas
                : AppColors.greenLight;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.greenLight,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.eco_rounded, color: AppColors.green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    'SL: ${item.quantity}${item.unit.isEmpty ? '' : ' ${item.unit}'}'
                    '${item.expiryDate == null ? '' : ' · HSD ${_formatDate(item.expiryDate!)}'}',
                    style: TextStyle(color: dateColor, fontSize: 11),
                  ),
                ],
              ),
            ),
            _StatusPill(
              text: expired
                  ? 'Hết hạn'
                  : warning
                      ? 'Sắp hết hạn'
                      : item.expiryDate == null
                          ? 'Chưa có hạn'
                          : 'Còn hạn',
              color: dateColor,
              background: dateBackground,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFridge extends StatelessWidget {
  const _EmptyFridge();

  @override
  Widget build(BuildContext context) {
    return const SurfaceCard(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.kitchen_outlined, size: 38, color: AppColors.muted),
            SizedBox(height: 10),
            Text('Tủ lạnh đang trống',
                style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Thêm thực phẩm để theo dõi hạn sử dụng.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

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

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w700)),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _formatDateIso(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _errorMessage(Object error) =>
    error.toString().replaceFirst('Exception: ', '');

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
