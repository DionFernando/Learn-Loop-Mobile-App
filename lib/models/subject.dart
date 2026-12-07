import 'package:cloud_firestore/cloud_firestore.dart';

class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int colorValue;
  final DateTime createdAt;

  factory Subject.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Subject(
      id: doc.id,
      name: data['name'] as String? ?? 'Untitled',
      colorValue: data['colorValue'] as int? ?? 0xFF2E75B6,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
