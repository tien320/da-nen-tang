import 'package:dicho/api.dart';
import 'package:dicho/main.dart';
import 'package:dicho/design.dart';
import 'package:dicho/features/common.dart';
import 'package:dicho/features/meals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class MealApi extends Api {
  final plans = <Map<String, dynamic>>[];
  Map<String, dynamic>? saved;
  @override
  Future<dynamic> get(String path, [Map<String, String>? query]) async {
    if (path == 'shopping' || path == 'notifications') return [];
    if (path == 'recipe/categories' || path == 'food/unit') return [];
    if (path == 'meal') return plans;
    if (path == 'food') {
      return [
        {'name': 'Trứng', 'foodCategoryName': 'Trứng', 'unitName': 'quả'},
      ];
    }
    final recipes = [
      {
        'id': 7,
        'name': 'Trứng chiên',
        'foodName': 'Trứng',
        'description': 'Món sáng',
        'htmlContent': 'Đánh trứng.\nChiên trứng.',
        'missingIngredients': [],
        'ingredients': ['Trứng'],
        'ingredientCount': 1,
        'availableCount': 1,
        'canCook': true,
      },
      {
        'id': 8,
        'name': 'Trứng hấp sữa',
        'foodName': 'Trứng',
        'description': 'Món phụ',
        'htmlContent': 'Đánh trứng với sữa.\nHấp chín.',
        'missingIngredients': ['Sữa tươi'],
        'ingredients': ['Trứng', 'Sữa tươi'],
        'ingredientCount': 2,
        'availableCount': 1,
      },
    ];
    if (path.startsWith('recipe/7')) return recipes.first;
    return recipes;
  }

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? data]) async {
    saved = data;
    plans.add({...data!, 'id': 9, 'dishName': 'Trứng chiên'});
    return plans.last;
  }
}

void main() {
  for (final width in [360.0, 1160.0]) {
    testWidgets('Open cookbook directly and read steps at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = MealApi()
        ..user = {'groupId': 1, 'name': 'Demo', 'username': 'demo'};
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: HomeShell(api: api),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thực đơn').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Công thức').first);
      await tester.pumpAndSettle();
      expect(find.text('Công thức nấu ăn'), findsOneWidget);
      expect(find.text('Trứng hấp sữa'), findsOneWidget);
      await tester.tap(find.text('Đủ nguyên liệu'));
      await tester.pumpAndSettle();
      expect(find.text('Trứng hấp sữa'), findsNothing);
      await tester.ensureVisible(find.text('Trứng chiên'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trứng chiên'));
      await tester.pumpAndSettle();
      expect(find.text('Đánh trứng.'), findsOneWidget);
      expect(find.text('Chiên trứng.'), findsOneWidget);
      final schedule = find.text('Lên lịch món này');
      await tester.ensureVisible(schedule);
      await tester.pumpAndSettle();
      await tester.tap(schedule);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lưu'));
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(api.saved?['recipeId'], 7);
      expect(find.text('Lịch ăn'), findsOneWidget);
      expect(find.text('Trứng chiên'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Scheduling a recipe submits its ID and displays the dish name', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1160, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = MealApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: MealsPage(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Công thức').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trứng chiên'));
    await tester.pumpAndSettle();
    final schedule = find.text('Lên lịch món này');
    await tester.ensureVisible(schedule);
    await tester.tap(schedule);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Trứng chiên'), findsOneWidget);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(api.saved?['recipeId'], 7);
    expect(api.saved?['dishName'], 'Trứng chiên');
    expect(api.saved?['timestamp'], isoDay(DateTime.now()));
    expect(find.text('Trứng chiên'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
