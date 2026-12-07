import 'package:cloud_firestore/cloud_firestore.dart';

/// A topic inside a subject, e.g. "Agile Methods".
/// Stored at users/{uid}/topics/{topicId}, with a subjectId field.
/// Topics are kept in one flat collection so the review schedule and the
/// dashboard can read every topic in a single query.
class Topic {
  const Topic({
    required this.id,
    required this.subjectId,
    required this.name,
    required this.createdAt,
    this.extractedText,
    this.shortNotes,
    this.summary,
    this.pageCount = 0,
    this.easiness = 2.5,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.nextReview,
    this.lastScore,
  });

  final String id;
  final String subjectId;
  final String name;
  final DateTime createdAt;

  // Filled in by Steps 3 and 4 (upload, OCR and AI generation).
  final String? extractedText;
  final String? shortNotes;
  final String? summary;
  final int pageCount;

  // SM-2 spaced-repetition fields, used in Step 6.
  final double easiness;
  final int repetitions;
  final int intervalDays;
  final DateTime? nextReview;
  final double? lastScore; // 0.0 to 1.0, the last quiz result

  bool get hasText => extractedText != null && extractedText!.trim().isNotEmpty;
  bool get hasNotes => shortNotes != null && shortNotes!.trim().isNotEmpty;
  bool get isDueForReview => nextReview != null && !nextReview!.isAfter(DateTime.now());

  /// Short label for lists.
  String get statusLabel {
    if (isDueForReview) return 'Review due';
    if (hasNotes) return 'Notes ready';
    if (hasText) return 'Text extracted';
    return 'No notes yet';
  }

  factory Topic.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Topic(
      id: doc.id,
      subjectId: data['subjectId'] as String? ?? '',
      name: data['name'] as String? ?? 'Untitled',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      extractedText: data['extractedText'] as String?,
      shortNotes: data['shortNotes'] as String?,
      summary: data['summary'] as String?,
      pageCount: (data['pageCount'] as num?)?.toInt() ?? 0,
      easiness: (data['easiness'] as num?)?.toDouble() ?? 2.5,
      repetitions: (data['repetitions'] as num?)?.toInt() ?? 0,
      intervalDays: (data['intervalDays'] as num?)?.toInt() ?? 0,
      nextReview: (data['nextReview'] as Timestamp?)?.toDate(),
      lastScore: (data['lastScore'] as num?)?.toDouble(),
    );
  }
}
