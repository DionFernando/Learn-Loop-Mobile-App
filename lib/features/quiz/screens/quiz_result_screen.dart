import 'package:flutter/material.dart';

import '../../../models/quiz_attempt.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/data_service.dart';
import '../quiz_support.dart';
import '../widgets/explanation_panel.dart';
import 'quiz_screen.dart';

class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({
    super.key,
    required this.attempt,
    required this.topic,
    required this.subject,
    required this.data,
    required this.support,
    this.saved = true,
  });

  final QuizAttempt attempt;
  final Topic topic;
  final Subject subject;
  final DataService data;
  final QuizSupport support;
  final bool saved;

  static const _letters = ['A', 'B', 'C', 'D'];

  String get _headline {
    final s = attempt.score;
    if (s == 1) return 'Perfect score!';
    if (s >= 0.8) return 'Great work!';
    if (s >= 0.5) return 'Good effort';
    return 'Keep practising';
  }

  Color _barColor(double ratio) {
    if (ratio >= 0.8) return Colors.green.shade600;
    if (ratio >= 0.5) return Colors.orange.shade600;
    return Colors.red.shade600;
  }

  void _retryMistakes(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          topic: topic,
          subject: subject,
          data: data,
          questions: attempt.mistakes.map((a) => a.question).toList(),
          isRetry: true,
          support: support,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(subject.colorValue);
    final percent = (attempt.score * 100).round();
    final mistakes = attempt.mistakes;
    final subtopics = attempt.bySubtopic;

    return Scaffold(
      appBar: AppBar(title: Text(attempt.isRetry ? 'Retry results' : 'Quiz results')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    height: 86,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: attempt.score,
                          strokeWidth: 8,
                          color: _barColor(attempt.score),
                          backgroundColor: Colors.grey.shade200,
                        ),
                        Center(
                          child: Text(
                            '$percent%',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_headline, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          '${attempt.correct} of ${attempt.total} correct',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                        if (!saved) ...[
                          const SizedBox(height: 6),
                          Text(
                            'This result could not be saved (check your connection).',
                            style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (subtopics.length > 1) ...[
            const Text('By sub-topic', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Weakest first', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
            const SizedBox(height: 10),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (final e in subtopics) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          Text(
                            '${e.value.correct}/${e.value.total}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: e.value.ratio,
                          minHeight: 7,
                          color: _barColor(e.value.ratio),
                          backgroundColor: Colors.grey.shade200,
                        ),
                      ),
                      if (e != subtopics.last) const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          if (mistakes.isNotEmpty) ...[
            Text(
              'Review your mistakes (${mistakes.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final a in mistakes) ...[
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.question.question, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35)),
                      const SizedBox(height: 10),
                      _AnswerLine(
                        icon: Icons.cancel,
                        color: Colors.red.shade700,
                        label: 'Your answer',
                        text: '${_letters[a.selectedIndex]}. ${a.question.options[a.selectedIndex]}',
                      ),
                      const SizedBox(height: 6),
                      _AnswerLine(
                        icon: Icons.check_circle,
                        color: Colors.green.shade700,
                        label: 'Correct answer',
                        text: '${_letters[a.question.correctIndex]}. ${a.question.correctAnswer}',
                      ),
                      const SizedBox(height: 12),
                      ExplanationPanel(
                        support: support,
                        question: a.question,
                        selectedIndex: a.selectedIndex,
                        color: color,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],

          const SizedBox(height: 8),
          if (mistakes.isNotEmpty) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: () => _retryMistakes(context),
              icon: const Icon(Icons.replay),
              label: Text('Retry ${mistakes.length} mistake${mistakes.length == 1 ? '' : 's'}'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({
    required this.icon,
    required this.color,
    required this.label,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '$label: ', style: TextStyle(color: Colors.grey.shade700)),
                TextSpan(text: text),
              ],
            ),
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
        ),
      ],
    );
  }
}
