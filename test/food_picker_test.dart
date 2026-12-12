import 'package:dicho/api.dart';
import 'package:dicho/design.dart';
import 'package:dicho/features/food_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class PickerApi extends Api {
  Map<String, dynamic>? submitted;
  bool fail = false;
  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? data]) async {
    if (fail) throw const ApiException('Mạng gián đoạn');
    submitted = data;
    return [];
  }
}

void main() {
  testWidgets(
    'Select across categories, exclude duplicates, and submit decimal quantities at 360px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = PickerApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => FoodPicker(
                    api: api,
                    listId: 7,
                    usedNames: {'Trứng gà'},
                    foods: [
                      {
                        'name': 'Cá hồi',
                        'foodCategoryName': 'Thịt cá',
                        'unitName': 'kg',
                      },
                      {
                        'name': 'Cà chua',
                        'foodCategoryName': 'Rau củ',
                        'unitName': 'kg',
                      },
                      {
                        'name': 'Trứng gà',
                        'foodCategoryName': 'Sữa và trứng',
                        'unitName': 'quả',
                      },
                    ],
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
      await tester.enterText(find.byType(TextField).first, 'ca hoi');
      await tester.pumpAndSettle();
      expect(find.text('Cá hồi'), findsOneWidget);
      expect(find.text('Cà chua'), findsNothing);
      await tester.tap(find.text('Cá hồi'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('quantity-Cá hồi')),
        '1,5',
      );
      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cà chua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đã chọn (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Trứng gà'), findsNothing);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      api.fail = true;
      await tester.tap(find.text('Thêm 2 món'));
      await tester.pumpAndSettle();
      expect(find.text('Mạng gián đoạn'), findsOneWidget);
      api.fail = false;
      await tester.tap(find.text('Thêm 2 món'));
      await tester.pumpAndSettle();
      expect(api.submitted?['listId'], 7);
      expect(api.submitted?['tasks'], [
        {'foodName': 'Cá hồi', 'quantity': 1.5},
        {'foodName': 'Cà chua', 'quantity': 1.0},
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
