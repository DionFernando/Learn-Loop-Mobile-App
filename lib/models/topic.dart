import 'package:cloud_firestore/cloud_firestore.dart';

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
    this.questionCount = 0,
    this.textUpdatedAt,
    this.notesGeneratedAt,
    this.lastQuizAt,
    this.attemptCount = 0,
  });

  final String id;
  final String subjectId;
  final String name;
  final DateTime createdAt;

  final String? extractedText;
  final String? shortNotes;
  final String? summary;
  final int pageCount;

  final double easiness;
  final int repetitions;
  final int intervalDays;
  final DateTime? nextReview;
  final double? lastScore;

  final int questionCount;
  final DateTime? textUpdatedAt;
  final DateTime? notesGeneratedAt;

  final DateTime? lastQuizAt;
  final int attemptCount;

  bool get notesOutdated =>
      hasNotes &&
      textUpdatedAt != null &&
      notesGeneratedAt != null &&
      textUpdatedAt!.isAfter(notesGeneratedAt!);

  bool get hasText => extractedText != null && extractedText!.trim().isNotEmpty;
  bool get hasNotes => shortNotes != null && shortNotes!.trim().isNotEmpty;
  bool get isDueForReview => nextReview != null && !nextReview!.isAfter(DateTime.now());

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
      questionCount: (data['questionCount'] as num?)?.toInt() ?? 0,
      textUpdatedAt: (data['textUpdatedAt'] as Timestamp?)?.toDate(),
      notesGeneratedAt: (data['notesGeneratedAt'] as Timestamp?)?.toDate(),
      lastQuizAt: (data['lastQuizAt'] as Timestamp?)?.toDate(),
      attemptCount: (data['attemptCount'] as num?)?.toInt() ?? 0,
    );
  }
}
