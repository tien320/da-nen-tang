import 'dart:io';
import 'dart:ui' as ui;

import 'package:dicho/api.dart';
import 'package:dicho/design.dart';
import 'package:dicho/features/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubApi extends Api {
  @override
  Map<String, dynamic> get user => {
        'id': 17,
        'username': 'testui',
        'name': 'Test User',
        'isLeader': true,
        'groupId': 11,
      };

  @override
  Future<dynamic> get(String path, [Map<String, String>? query]) async {
    switch (path) {
      case 'shopping':
        return [
          {
            'id': 1,
            'name': 'Đi chợ cuối tuần',
            'date': '2026-12-12',
            'assignToUsername': 'testui',
            'note': '',
          },
        ];
      case 'shopping/task':
        return [
          {
            'id': 10,
            'listId': 1,
            'foodName': 'Cà chua',
            'unitName': 'kg',
            'quantity': 1,
            'purchased': false,
          },
        ];
      case 'food':
        return [
          {'name': 'Cá hồi', 'foodCategoryName': 'Thịt cá', 'unitName': 'kg'},
          {'name': 'Cà chua', 'foodCategoryName': 'Rau củ', 'unitName': 'kg'},
          {'name': 'Rau muống', 'foodCategoryName': 'Rau củ', 'unitName': 'bó'},
          {'name': 'Sữa tươi', 'foodCategoryName': 'Sữa và trứng', 'unitName': 'hộp'},
        ];
      case 'user/group':
        return [
          {'username': 'testui', 'name': 'Test User'},
        ];
      default:
        return [];
    }
  }
}

void main() {
  testWidgets('Capture before screenshot', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: ShoppingPage(api: _StubApi())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm món'));
    await tester.pumpAndSettle();

    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    final out = File(
      r'C:\Users\PC\.gemini\antigravity\brain\6d560c8d-2da2-4a26-988e-941bc0358373\before_them_mon.png',
    );
    await tester.runAsync(() => out.writeAsBytes(bytes!));
  });
}
