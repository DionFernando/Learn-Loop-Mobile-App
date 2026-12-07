import 'package:flutter/material.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/data_service.dart';

/// One topic: its notes, summary and quiz.
/// Step 3 adds note upload and OCR; Step 4 adds AI notes and quizzes.
class TopicScreen extends StatefulWidget {
  const TopicScreen({
    super.key,
    required this.topicId,
    required this.subject,
    required this.data,
  });

  final String topicId;
  final Subject subject;
  final DataService data;

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  late final Stream<Topic?> _topic = widget.data.watchTopic(widget.topicId);

  @override
  Widget build(BuildContext context) {
    final color = Color(widget.subject.colorValue);

    return StreamBuilder<Topic?>(
      stream: _topic,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final topic = snap.data;
        if (topic == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This topic no longer exists.')),
          );
        }

        return Scaffold(
          appBar: AppBar(title: Text(topic.name)),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: Icon(Icons.menu_book_rounded, size: 18, color: color),
                  label: Text(widget.subject.name),
                  backgroundColor: color.withValues(alpha: 0.08),
                  side: BorderSide.none,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.photo_camera_outlined, size: 48, color: color),
                      const SizedBox(height: 12),
                      const Text(
                        'No notes yet',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add photos of your lecture notes or slides. LearnLoop will turn them '
                        'into short notes, a summary and a quiz.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: color),
                        onPressed: () => showSnack(context, 'Note upload is added in Step 3.'),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Add notes'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
