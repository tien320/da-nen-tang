import 'package:dicho/features/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Quantity editor accepts Vietnamese decimal input with keyboard at 360px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => editEntry(
                  context,
                  'Ghi nhận tiêu thụ',
                  [
                    const EntryField(
                      'quantity',
                      'Số lượng',
                      type: FieldType.number,
                      limit: 4,
                    ),
                  ],
                  (values) async {
                    saved = Map.of(values);
                  },
                ),
                child: const Text('Mở'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(find.byType(TextFormField), '1,5');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(saved?['quantity'], '1,5');
      expect(tester.takeException(), isNull);
    },
  );
}
