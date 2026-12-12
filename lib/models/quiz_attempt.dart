import 'package:cloud_firestore/cloud_firestore.dart';

import 'quiz_question.dart';

class QuizAnswer {
  const QuizAnswer({required this.question, required this.selectedIndex});

  final QuizQuestion question;
  final int selectedIndex;

  bool get isCorrect => selectedIndex == question.correctIndex;

  Map<String, dynamic> toMap() => {
        'questionId': question.id,
        'subtopic': question.subtopic,
        'difficulty': question.difficulty,
        'selectedIndex': selectedIndex,
        'correctIndex': question.correctIndex,
        'isCorrect': isCorrect,
      };
}

class SubtopicScore {
  SubtopicScore(this.correct, this.total);
  int correct;
  int total;

  double get ratio => total == 0 ? 0 : correct / total;
}

class QuizAttempt {
  const QuizAttempt({
    required this.topicId,
    required this.subjectId,
    required this.answers,
    this.isRetry = false,
  });

  final String topicId;
  final String subjectId;
  final List<QuizAnswer> answers;

  final bool isRetry;

  int get correct => answers.where((a) => a.isCorrect).length;
  int get total => answers.length;
  double get score => total == 0 ? 0 : correct / total;

  List<QuizAnswer> get mistakes => answers.where((a) => !a.isCorrect).toList();

  List<MapEntry<String, SubtopicScore>> get bySubtopic {
    final map = <String, SubtopicScore>{};
    for (final a in answers) {
      final s = map.putIfAbsent(a.question.subtopic, () => SubtopicScore(0, 0));
      s.total++;
      if (a.isCorrect) s.correct++;
    }
    final entries = map.entries.toList()..sort((a, b) => a.value.ratio.compareTo(b.value.ratio));
    return entries;
  }

  Map<String, dynamic> toMap() => {
        'topicId': topicId,
        'subjectId': subjectId,
        'correct': correct,
        'total': total,
        'score': score,
        'isRetry': isRetry,
        'answers': answers.map((a) => a.toMap()).toList(),
        'createdAt': FieldValue.serverTimestamp(),
      };
}
