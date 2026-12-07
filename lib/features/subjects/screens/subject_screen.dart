import 'package:flutter/material.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/name_input_dialog.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/data_service.dart';
import '../../notes/screens/topic_screen.dart';

/// Lists the topics of one subject.
class SubjectScreen extends StatefulWidget {
  const SubjectScreen({super.key, required this.subject, required this.data});

  final Subject subject;
  final DataService data;

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  late final Stream<List<Topic>> _topics = widget.data.watchTopics(widget.subject.id);

  Color get _color => Color(widget.subject.colorValue);

  Future<void> _addTopic() async {
    final result = await showNameInputDialog(
      context,
      title: 'New topic',
      label: 'Topic name, e.g. "Agile methods"',
      confirmText: 'Add',
    );
    if (result == null) return;
    try {
      await widget.data.addTopic(subjectId: widget.subject.id, name: result.name);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not add topic: $e');
    }
  }

  Future<void> _renameTopic(Topic topic) async {
    final result = await showNameInputDialog(
      context,
      title: 'Rename topic',
      label: 'Topic name',
      initialName: topic.name,
    );
    if (result != null) await widget.data.renameTopic(topic.id, result.name);
  }

  Future<void> _deleteTopic(Topic topic) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${topic.name}"?',
      message: 'Its notes, summary and quiz results will be deleted too.',
    );
    if (ok) await widget.data.deleteTopic(topic.id);
  }

  void _openTopic(Topic topic) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TopicScreen(topicId: topic.id, subject: widget.subject, data: widget.data),
      ),
    );
  }

  IconData _statusIcon(Topic t) {
    if (t.isDueForReview) return Icons.schedule;
    if (t.hasNotes) return Icons.check_circle_outline;
    if (t.hasText) return Icons.text_snippet_outlined;
    return Icons.photo_camera_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject.name)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTopic,
        backgroundColor: _color,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add topic'),
      ),
      body: StreamBuilder<List<Topic>>(
        stream: _topics,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load topics.\n${snap.error}', textAlign: TextAlign.center));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final topics = snap.data!;
          if (topics.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.topic_outlined, size: 56, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    Text(
                      'No topics yet.\nAdd one for each lecture or chapter.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: topics.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final t = topics[i];
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                  leading: CircleAvatar(
                    backgroundColor: _color.withValues(alpha: 0.12),
                    child: Icon(_statusIcon(t), color: _color),
                  ),
                  title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(t.statusLabel),
                  onTap: () => _openTopic(t),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'rename') _renameTopic(t);
                      if (value == 'delete') _deleteTopic(t);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
