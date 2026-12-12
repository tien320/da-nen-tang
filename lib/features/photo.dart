import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

Future<String?> pickPhoto() async {
  const formats = XTypeGroup(
    label: 'Ảnh JPEG, PNG, WebP',
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: [
      'public.jpeg',
      'public.png',
      'org.webmproject.webp',
    ],
  );
  final file = await openFile(acceptedTypeGroups: [formats]);
  if (file == null) return null;
  if (await file.length() > 1024 * 1024) {
    throw const FormatException('Hãy chọn ảnh có dung lượng tối đa 1 MB.');
  }
  final bytes = await file.readAsBytes();
  final mime = switch (bytes) {
    [0xff, 0xd8, 0xff, ...] => 'jpeg',
    [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...] => 'png',
    [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] => 'webp',
    _ => throw const FormatException('Hãy chọn tệp ảnh JPEG, PNG hoặc WebP.'),
  };
  return 'data:image/$mime;base64,${base64Encode(bytes)}';
}

Widget? photoThumbnail(String? dataUri, {double size = 46}) {
  if (dataUri == null || !dataUri.startsWith('data:image/')) return null;
  final uri = Uri.tryParse(dataUri)?.data;
  if (uri == null || !uri.isBase64) return null;
  try {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.memory(
        uri.contentAsBytes(),
        width: size,
        height: size,
        cacheWidth: (size * 3).round(),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox.square(
          dimension: size,
          child: const Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  } on FormatException {
    return null;
  }
}

(IconData, Color, Color) _categoryStyle(String category, String name) {
  final text = (category.isEmpty ? name : category).toLowerCase();
  if (text.contains('rau') ||
      text.contains('củ') ||
      text.contains('nấm') ||
      text.contains('hành') ||
      text.contains('cải')) {
    return (Icons.eco_rounded, const Color(0xff1e6b45), const Color(0xffddf3e4));
  }
  if (text.contains('thịt') ||
      text.contains('cá') ||
      text.contains('tôm') ||
      text.contains('hải sản') ||
      text.contains('gà') ||
      text.contains('bò') ||
      text.contains('heo')) {
    return (
      Icons.set_meal_rounded,
      const Color(0xffb83b2b),
      const Color(0xfffde6e2),
    );
  }
  if (text.contains('trái') ||
      text.contains('quả') ||
      text.contains('cam') ||
      text.contains('táo') ||
      text.contains('chuối')) {
    return (
      Icons.local_florist_rounded,
      const Color(0xffc2610c),
      const Color(0xfffeecd6),
    );
  }
  if (text.contains('sữa') ||
      text.contains('trứng') ||
      text.contains('bơ') ||
      text.contains('phô mai')) {
    return (
      Icons.egg_alt_rounded,
      const Color(0xff9c6b08),
      const Color(0xfffef4d6),
    );
  }
  if (text.contains('uống') ||
      text.contains('nước') ||
      text.contains('trà') ||
      text.contains('cà phê')) {
    return (
      Icons.local_drink_rounded,
      const Color(0xff146c94),
      const Color(0xffdff1fa),
    );
  }
  return (
    Icons.fastfood_rounded,
    const Color(0xff2d6a4f),
    const Color(0xffe3efe7),
  );
}

Widget foodVisual({
  String? image,
  String category = '',
  String name = '',
  double size = 48,
}) {
  final thumb = photoThumbnail(image, size: size);
  if (thumb != null) return thumb;
  final (icon, fg, bg) = _categoryStyle(category, name);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: fg, size: size * 0.52),
  );
}
