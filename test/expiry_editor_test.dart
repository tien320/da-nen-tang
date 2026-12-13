import 'package:dicho/features/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Newly created food stays selected when the form rebuilds', (tester) async {
    Map<String,dynamic>? saved;
    final options=['Trứng'];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      child:const Text('Thêm'),onPressed:()=>editEntry(context,'Nguyên liệu',[
        EntryField('foodName','Thực phẩm',type:FieldType.select,options:options,
          createOption:() async => 'Nấm rơm'),
      ],(v) async {saved=Map.of(v);}),
    )))));
    await tester.tap(find.text('Thêm'));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tạo thực phẩm mới'));await tester.pumpAndSettle();
    expect(find.text('Nấm rơm'),findsOneWidget);
    await tester.tap(find.text('Lưu'));await tester.pumpAndSettle();
    expect(saved?['foodName'],'Nấm rơm');
  });
  testWidgets('Expiry can be cleared and saved at 360px', (tester) async {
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
              child: const Text('Sửa'),
              onPressed: () => editEntry(
                context,
                'Hạn dùng',
                [
                  const EntryField(
                    'useWithin',
                    'Hạn sử dụng',
                    type: FieldType.day,
                    optional: true,
                    value: '2026-12-15',
                  ),
                ],
                (v) async {
                  saved = Map.of(v);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Sửa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Không có hạn'));
    await tester.pumpAndSettle();
    expect(find.text('Không có hạn'), findsOneWidget);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(saved?['useWithin'], '');
    expect(tester.takeException(), isNull);
  });
}
