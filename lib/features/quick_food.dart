import 'package:flutter/material.dart';

import '../api.dart';
import 'common.dart';

Future<RowData?> createFood(
  BuildContext context,
  Api api, {
  String name = '',
}) async {
  final categories = rows(await api.get('food/category'));
  final units = rows(await api.get('food/unit'));
  if (!context.mounted) return null;
  RowData? created;
  await editEntry(
    context,
    'Tạo thực phẩm mới',
    [
      EntryField('name', 'Tên thực phẩm', value: name),
      EntryField(
        'foodCategoryName',
        'Danh mục',
        type: FieldType.select,
        options: names(categories),
      ),
      EntryField(
        'unitName',
        'Đơn vị',
        type: FieldType.select,
        options: names(units),
      ),
      const EntryField(
        'image',
        'Hình ảnh',
        type: FieldType.photo,
        optional: true,
      ),
    ],
    (v) async {
      created = Map<String, dynamic>.from(await api.post('food', v) as Map);
    },
  );
  return created;
}

Future<String?> suggestExpiry(
  BuildContext context,
  Api api,
  List<RowData> foods,
  Map<String, dynamic> values,
) async {
  final rules = rows(await api.get('food/storage-rules'));
  final category = foods
      .where((f) => f['name'] == values['foodName'])
      .firstOrNull?['foodCategoryName'];
  final rule = rules
      .where(
        (r) => r['category'] == category && r['location'] == values['location'],
      )
      .firstOrNull;
  if (rule == null) {
    if (context.mounted) {
      message(
        context,
        'Chưa có cấu hình cho danh mục và vị trí này. Hãy nhập hạn trên bao bì.',
      );
    }
    return null;
  }
  return isoDay(
    DateTime.now().add(Duration(days: (rule['days'] as num).toInt())),
  );
}
