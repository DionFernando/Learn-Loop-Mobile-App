import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../models/quiz_attempt.dart';
import '../../../models/quiz_question.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/data_service.dart';
import '../quiz_support.dart';
import '../widgets/explanation_panel.dart';
import '../widgets/option_tile.dart';
import 'quiz_result_screen.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({
    super.key,
    required this.topic,
    required this.subject,
    required this.data,
    this.questions,
    this.isRetry = false,
    this.support,
  });

  final Topic topic;
  final Subject subject;
  final DataService data;

  final List<QuizQuestion>? questions;

  final bool isRetry;

  final QuizSupport? support;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  static const _letters = ['A', 'B', 'C', 'D'];

  late final QuizSupport _support =
      widget.support ?? QuizSupport(topic: widget.topic, subject: widget.subject);

  List<QuizQuestion>? _questions;
  String? _loadError;
  int _index = 0;
  int? _selected;
  bool _checked = false;
  final List<QuizAnswer> _answers = [];
  bool _finishing = false;

  Color get _color => Color(widget.subject.colorValue);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = widget.questions ?? await widget.data.getQuestions(widget.topic.id);
      final shuffled = List<QuizQuestion>.of(list)..shuffle(Random());
      if (mounted) setState(() => _questions = shuffled);
    } catch (e) {
      if (mounted) setState(() => _loadError = 'Could not load the quiz: $e');
    }
  }

  QuizQuestion get _current => _questions![_index];
  bool get _isLast => _index == _questions!.length - 1;

  void _check() {
    if (_selected == null) return;
    setState(() {
      _checked = true;
      _answers.add(QuizAnswer(question: _current, selectedIndex: _selected!));
    });
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _checked = false;
    });
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    final attempt = QuizAttempt(
      topicId: widget.topic.id,
      subjectId: widget.subject.id,
      answers: List.of(_answers),
      isRetry: widget.isRetry,
    );

    var saved = true;
    try {
      await widget.data.saveAttempt(attempt);
    } catch (e) {
      saved = false;
      debugPrint('Saving attempt failed: $e');
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizResultScreen(
          attempt: attempt,
          topic: widget.topic,
          subject: widget.subject,
          data: widget.data,
          support: _support,
          saved: saved,
        ),
      ),
    );
  }

  OptionState _stateFor(int i) {
    if (!_checked) return i == _selected ? OptionState.selected : OptionState.normal;
    if (i == _current.correctIndex) return OptionState.correct;
    if (i == _selected) return OptionState.wrong;
    return OptionState.faded;
  }

  Future<bool> _confirmQuit() async {
    if (_answers.isEmpty) return true;
    return showConfirmDialog(
      context,
      title: 'Quit the quiz?',
      message: 'Your answers so far will not be saved.',
      confirmText: 'Quit',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(_loadError!)));
    }
    if (_questions == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_questions!.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.topic.name)),
        body: const Center(child: Text('This topic has no quiz questions yet.')),
      );
    }

    final q = _current;
    final total = _questions!.length;
    final wasCorrect = _checked && _selected == q.correctIndex;

    return PopScope(
      canPop: _answers.isEmpty || _finishing,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _confirmQuit() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isRetry ? 'Retry mistakes' : widget.topic.name),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Question ${_index + 1} of $total',
                          style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        Text(
                          '${_answers.where((a) => a.isCorrect).length} correct',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (_index + (_checked ? 1 : 0)) / total,
                        minHeight: 6,
                        color: _color,
                        backgroundColor: _color.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(q.subtopic, style: TextStyle(fontSize: 12.5, color: _color)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      q.question,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.35),
                    ),
                    const SizedBox(height: 18),
                    for (var i = 0; i < q.options.length; i++) ...[
                      OptionTile(
                        letter: _letters[i],
                        text: q.options[i],
                        state: _stateFor(i),
                        color: _color,
                        onTap: _checked ? null : () => setState(() => _selected = i),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_checked) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            wasCorrect ? Icons.check_circle : Icons.cancel,
                            color: wasCorrect ? Colors.green.shade700 : Colors.red.shade700,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            wasCorrect ? 'Correct!' : 'Not quite. The answer is ${_letters[q.correctIndex]}.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: wasCorrect ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                      if (!wasCorrect) ...[
                        const SizedBox(height: 12),
                        ExplanationPanel(
                          key: ValueKey('${q.id}:$_selected'),
                          support: _support,
                          question: q,
                          selectedIndex: _selected!,
                          color: _color,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: _checked
                    ? FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: _color),
                        onPressed: _finishing ? null : _next,
                        child: _finishing
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : Text(_isLast ? 'See results' : 'Next question'),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: _color),
                        onPressed: _selected == null ? null : _check,
                        child: const Text('Check answer'),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
