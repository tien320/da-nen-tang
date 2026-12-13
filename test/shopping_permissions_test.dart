import 'package:dicho/api.dart';
import 'package:dicho/design.dart';
import 'package:dicho/features/common.dart';
import 'package:dicho/features/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ShoppingPermissionApi extends Api {
  ShoppingPermissionApi(this.creatorId) {
    user = {'id': 2, 'username': 'member', 'isLeader': false};
  }
  final int creatorId;
  @override
  Future<dynamic> get(String path, [Map<String, String>? query]) async =>
      switch (path) {
        'shopping' => [
          {
            'id': 1,
            'name': 'Danh sách gia đình',
            'creatorId': creatorId,
            'assignToUsername': 'leader',
            'date': isoDay(DateTime.now()),
            'note': '',
          },
        ],
        'user/group' => [
          {'username': 'member'},
          {'username': 'leader'},
        ],
        _ => [],
      };
}

void main() {
  for (final creatorId in [2, 3]) {
    testWidgets('Shopping controls respect creator $creatorId at 360px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: ShoppingPage(api: ShoppingPermissionApi(creatorId)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Open if initially collapsed, then scroll to list actions.
      if (find.text('Thêm món').evaluate().isEmpty) {
        await tester.tap(find.text('Danh sách gia đình'));
        await tester.pumpAndSettle();
      }
      if (creatorId == 2) {
        final menu = find.byTooltip('Tùy chọn');
        expect(menu, findsOneWidget);
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        await tester.tap(menu);
        await tester.pumpAndSettle();
        expect(find.text('Chỉnh sửa'), findsOneWidget);
        expect(find.text('Xóa'), findsOneWidget);
      } else {
        expect(find.byTooltip('Tùy chọn'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
