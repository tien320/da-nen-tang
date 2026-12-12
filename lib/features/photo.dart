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

Widget? photoThumbnail(String? dataUri, {double size = 42}) {
  if (dataUri == null || !dataUri.startsWith('data:image/')) return null;
  final uri = Uri.tryParse(dataUri)?.data;
  if (uri == null || !uri.isBase64) return null;
  try {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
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
