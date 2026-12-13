import 'dart:io';
import 'dart:ui' as ui;

import 'package:dicho/api.dart';
import 'package:dicho/design.dart';
import 'package:dicho/features/recipes.dart';
import 'package:dicho/features/recipe_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class CookingApi extends Api {
  bool favorite = false;
  double stock = 6;
  int completeCount = 0;
  Map<String, dynamic>? saved;
  final calls = <String>[];
  @override
  Future<dynamic> get(String path, [Map<String, String>? query]) async {
    if (path == 'shopping') return [];
    final portion = int.parse(query?['servings'] ?? '2');
    return {
      'id': 7,
      'name': 'Trứng cuộn',
      'description': 'Món trứng cho gia đình',
      'servings': 2,
      'selectedServings': portion,
      'prepMinutes': 5,
      'cookMinutes': 10,
      'favorite': favorite,
      'quantified': true,
      'canCook': stock >= portion,
      'images': [],
      'steps': [
        {'instruction': 'Đánh trứng.'},
        {'instruction': 'Chiên chín và cuộn lại.'},
      ],
      'ingredientDetails': [
        {
          'foodName': 'Trứng',
          'quantity': portion,
          'unitName': 'quả',
          'stockUnit': 'quả',
          'availableQuantity': stock,
          'missingQuantity': 0,
          'status': 'enough',
        },
      ],
    };
  }

  @override
  Future<dynamic> put(String path, [Map<String, dynamic>? data]) async {
    favorite = true;
    return {};
  }

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? data]) async {
    calls.add(path);
    saved = data;
    if (path == 'recipe') return {'id': 9};
    if (path.endsWith('/shopping')) return {'added': 0};
    if (path == 'cooking') return {'id': 20};
    if (path == 'cooking/20/complete') {
      completeCount++;
      stock -= 3;
      return {'status': 'completed'};
    }
    return {};
  }
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [360.0, 1160.0]) {
    testWidgets('Measured recipe portions, favorites and cooking at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = CookingApi();
      final capture = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: RepaintBoundary(
            key: capture,
            child: RecipeDetailPage(api: api, recipeId: 7, openMeals: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Yêu thích'));
      expect(api.favorite, true);
      await tapVisible(tester, find.byTooltip('Tăng khẩu phần'));
      expect(find.text('3 người'), findsOneWidget);
      expect(find.text('Trứng · 3 quả'), findsOneWidget);
      await tapVisible(tester, find.text('Bắt đầu nấu'));
      expect(api.saved?['servings'], 3);
      expect(api.saved?['idempotencyKey'], isNotEmpty);
      await tapVisible(tester, find.text('Đã nấu xong'));
      expect(find.text('Hoàn thành món ăn?'), findsOneWidget);
      await tapVisible(tester, find.text('Xác nhận'));
      expect(api.completeCount, 1);
      expect(api.stock, 3);
      expect(find.text('Bắt đầu nấu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (width == 360) {
        await tapVisible(tester, find.byTooltip('Giảm khẩu phần'));
        final boundary =
            capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await boundary.toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final file = File('build/qa/recipe-detail-360.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
      }
    });
  }
  testWidgets(
    'Recipe editor saves measured ingredients with keyboard open at 360px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final api = CookingApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RecipeEditor(
                      api: api,
                      foods: const [
                        {'name': 'Trứng', 'unitName': 'quả'},
                      ],
                      categories: const [],
                      units: const [
                        {'name': 'quả'},
                      ],
                    ),
                  ),
                ),
                child: const Text('Mở'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      for (final entry in {
        'Tên món': 'Trứng chiên',
        'Mô tả ngắn': 'Món sáng',
        'Số người': '2',
        'Chuẩn bị (phút)': '5',
        'Nấu (phút)': '10',
        'Số lượng': '2',
        'Cách làm, mỗi bước một dòng': 'Đánh trứng.\nChiên chín.',
      }.entries) {
        final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == entry.key,
        );
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, entry.value);
        await tester.pumpAndSettle();
      }
      await tapVisible(tester, find.text('Lưu công thức'));
      expect(api.saved?['servings'], 2);
      expect((api.saved?['ingredientDetails'] as List).first['quantity'], '2');
      expect((api.saved?['steps'] as List).length, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
