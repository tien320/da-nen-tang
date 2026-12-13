import 'package:dicho/admin.dart';
import 'package:dicho/api.dart';
import 'package:dicho/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class AdminApi extends Api {
  String? selectedGroup;
  @override
  Future<dynamic> get(String path, [Map<String, String>? query]) async {
    if (path == 'admin/families') {
      return [
        {
          'id': 12,
          'leaderName': 'Nguyễn Văn Thành tên trưởng nhóm rất dài để kiểm tra màn hình nhỏ',
        },
      ];
    }
    if (path == 'admin/food') {
      selectedGroup = query?['groupId'];
      return [
        {'name': 'Trứng', 'foodCategoryName': 'Trứng', 'unitName': 'quả'},
      ];
    }
    if (path == 'admin/settings') {
      return [
        {'name': 'expiryReminderDays', 'value': '3'},
      ];
    }
    return [];
  }
}

void main() {
  testWidgets('Admin selects family foods at 360px without overflowing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = AdminApi();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: AdminPage(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thực phẩm gia đình'));
    await tester.pumpAndSettle();
    expect(api.selectedGroup, '12');
    expect(find.text('Trứng'), findsOneWidget);
    expect(find.text('Thêm thực phẩm'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cấu hình'));
    await tester.pumpAndSettle();
    expect(find.text('Nhắc trước hạn dùng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
