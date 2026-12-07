import 'package:cloud_firestore/cloud_firestore.dart';

class QuizQuestion {
  const QuizQuestion({
    this.id = '',
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.subtopic,
    required this.sourceQuote,
    this.difficulty = 'medium',
    this.grounded = true,
    this.order = 0,
  });

  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;

  final String subtopic;
  final String sourceQuote;

  final String difficulty;

  final bool grounded;

  final int order;

  String get correctAnswer => options[correctIndex];

  Map<String, dynamic> toMap() => {
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'subtopic': subtopic,
        'sourceQuote': sourceQuote,
        'difficulty': difficulty,
        'grounded': grounded,
        'order': order,
      };

  factory QuizQuestion.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return QuizQuestion(
      id: doc.id,
      question: data['question'] as String? ?? '',
      options: (data['options'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      correctIndex: (data['correctIndex'] as num?)?.toInt() ?? 0,
      subtopic: data['subtopic'] as String? ?? 'General',
      sourceQuote: data['sourceQuote'] as String? ?? '',
      difficulty: data['difficulty'] as String? ?? 'medium',
      grounded: data['grounded'] as bool? ?? true,
      order: (data['order'] as num?)?.toInt() ?? 0,
    );
  }
}
