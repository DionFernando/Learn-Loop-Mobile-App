import 'package:flutter/material.dart';

import '../../../models/quiz_question.dart';
import '../../../services/ai_service.dart';
import '../quiz_support.dart';

class ExplanationPanel extends StatefulWidget {
  const ExplanationPanel({
    super.key,
    required this.support,
    required this.question,
    required this.selectedIndex,
    required this.color,
    this.autoLoad = false,
  });

  final QuizSupport support;
  final QuizQuestion question;
  final int selectedIndex;
  final Color color;
  final bool autoLoad;

  @override
  State<ExplanationPanel> createState() => _ExplanationPanelState();
}

class _ExplanationPanelState extends State<ExplanationPanel> {
  MistakeExplanation? _explanation;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _explanation = widget.support.cached(widget.question, widget.selectedIndex);
    if (_explanation == null && widget.autoLoad) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.support.explain(widget.question, widget.selectedIndex);
      if (mounted) setState(() => _explanation = result);
    } on AiFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not get an explanation: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: widget.color),
            ),
            const SizedBox(width: 12),
            const Text('Explaining using your notes…'),
          ],
        ),
      );
    }

    if (_explanation == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
            ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: widget.color,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _load,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: Text(_error == null ? 'Explain with AI' : 'Try again'),
          ),
        ],
      );
    }

    final source = widget.support.sourceFor(widget.question);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 18, color: widget.color),
              const SizedBox(width: 6),
              Text('Why?', style: TextStyle(fontWeight: FontWeight.w700, color: widget.color)),
            ],
          ),
          const SizedBox(height: 8),
          Text(_explanation!.explanation, style: const TextStyle(fontSize: 14.5, height: 1.45)),
          if (_explanation!.tip.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline, size: 18, color: Colors.amber.shade800),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _explanation!.tip,
                    style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, height: 1.4),
                  ),
                ),
              ],
            ),
          ],
          if (source.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'From your notes',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border(left: BorderSide(color: widget.color, width: 3)),
              ),
              child: Text(
                '"$source"',
                style: TextStyle(fontSize: 13, height: 1.4, color: Colors.grey.shade800),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'AI explanations can contain mistakes. Check them against your notes.',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
