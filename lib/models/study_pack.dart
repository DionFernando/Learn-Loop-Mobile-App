import 'quiz_question.dart';

class NoteSection {
  const NoteSection({required this.heading, required this.points});
  final String heading;
  final List<String> points;
}

class StudyPack {
  const StudyPack({
    required this.summary,
    required this.sections,
    required this.questions,
  });

  final String summary;
  final List<NoteSection> sections;
  final List<QuizQuestion> questions;

  String get notesMarkdown {
    final buffer = StringBuffer();
    for (final s in sections) {
      buffer.writeln('## ${s.heading}');
      for (final p in s.points) {
        buffer.writeln('- $p');
      }
      buffer.writeln();
    }
    return buffer.toString().trim();
  }

  int get groundedCount => questions.where((q) => q.grounded).length;
}
