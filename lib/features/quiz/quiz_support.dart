import '../../models/quiz_question.dart';
import '../../models/subject.dart';
import '../../models/topic.dart';
import '../../services/ai_service.dart';
import '../../services/note_retriever.dart';

class QuizSupport {
  QuizSupport({required this.topic, required this.subject, AiService? ai}) : _ai = ai ?? AiService();

  final Topic topic;
  final Subject subject;
  final AiService _ai;
  final Map<String, MistakeExplanation> _cache = {};

  String get _notes => topic.extractedText ?? topic.shortNotes ?? '';

  List<String> passagesFor(QuizQuestion q) => NoteRetriever.topPassages(
        _notes,
        '${q.question} ${q.correctAnswer} ${q.sourceQuote}',
        mustInclude: q.grounded ? q.sourceQuote : null,
      );

  String sourceFor(QuizQuestion q) {
    if (q.grounded && q.sourceQuote.isNotEmpty) return q.sourceQuote;
    final passages = passagesFor(q);
    if (passages.isEmpty) return q.sourceQuote;
    final p = passages.first;
    return p.length > 350 ? '${p.substring(0, 350)}…' : p;
  }

  MistakeExplanation? cached(QuizQuestion q, int selected) => _cache['${q.id}:$selected'];

  Future<MistakeExplanation> explain(QuizQuestion q, int selected) async {
    final key = '${q.id}:$selected';
    final hit = _cache[key];
    if (hit != null) return hit;

    final result = await _ai.explainMistake(
      subjectName: subject.name,
      topicName: topic.name,
      question: q,
      selectedIndex: selected,
      passages: passagesFor(q),
    );
    _cache[key] = result;
    return result;
  }
}
