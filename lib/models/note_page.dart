import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

class NotePage {
  const NotePage({
    required this.id,
    required this.index,
    required this.text,
    required this.createdAt,
    this.localImagePath,
    this.source = 'ocr',
  });

  final String id;
  final int index;
  final String text;
  final DateTime createdAt;
  final String? localImagePath;

  final String source;

  int get wordCount {
    final t = text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  bool get looksLow => wordCount < 15;

  bool get hasImage => localImagePath != null && File(localImagePath!).existsSync();

  factory NotePage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return NotePage(
      id: doc.id,
      index: (data['index'] as num?)?.toInt() ?? 0,
      text: data['text'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      localImagePath: data['localImagePath'] as String?,
      source: data['source'] as String? ?? 'ocr',
    );
  }
}
