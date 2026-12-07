import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/subject_colors.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/name_input_dialog.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/auth_service.dart';
import '../../../services/data_service.dart';
import '../../subjects/screens/subject_screen.dart';
import '../widgets/subject_card.dart';

/// Lists the user's subjects. Tapping one opens its topics.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user, required this.data});

  final User user;
  final DataService data;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Stream<List<Subject>> _subjects = widget.data.watchSubjects();
  late final Stream<List<Topic>> _topics = widget.data.watchAllTopics();

  String get _firstName {
    final name = widget.user.displayName;
    if (name == null || name.trim().isEmpty) return 'there';
    return name.trim().split(' ').first;
  }

  Future<void> _addSubject() async {
    final result = await showNameInputDialog(
      context,
      title: 'New subject',
      label: 'Subject name',
      confirmText: 'Add',
      colors: kSubjectColors,
    );
    if (result == null) return;
    try {
      await widget.data.addSubject(
        name: result.name,
        colorValue: result.colorValue ?? kSubjectColors.first,
      );
    } catch (e) {
      if (mounted) showSnack(context, 'Could not add subject: $e');
    }
  }

  Future<void> _showSubjectOptions(Subject subject) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () => Navigator.of(context).pop('rename'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              title: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.of(context).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'rename') {
      final result = await showNameInputDialog(
        context,
        title: 'Rename subject',
        label: 'Subject name',
        initialName: subject.name,
      );
      if (result != null) await widget.data.renameSubject(subject.id, result.name);
    } else if (action == 'delete') {
      final ok = await showConfirmDialog(
        context,
        title: 'Delete "${subject.name}"?',
        message: 'This also deletes all of its topics, notes and quiz results.',
      );
      if (ok) await widget.data.deleteSubject(subject.id);
    }
  }

  void _openSubject(Subject subject) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SubjectScreen(subject: subject, data: widget.data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('LearnLoop'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: auth.signOut,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addSubject,
        icon: const Icon(Icons.add),
        label: const Text('Add subject'),
      ),
      body: StreamBuilder<List<Subject>>(
        stream: _subjects,
        builder: (context, subjectSnap) {
          if (subjectSnap.hasError) {
            return _Message(icon: Icons.error_outline, text: 'Could not load subjects.\n${subjectSnap.error}');
          }
          if (!subjectSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final subjects = subjectSnap.data!;

          return StreamBuilder<List<Topic>>(
            stream: _topics,
            builder: (context, topicSnap) {
              final counts = <String, int>{};
              for (final t in topicSnap.data ?? const <Topic>[]) {
                counts[t.subjectId] = (counts[t.subjectId] ?? 0) + 1;
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hi $_firstName 👋',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subjects.isEmpty ? 'Start by adding a subject you are studying.' : 'Your subjects',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: subjects.isEmpty
                          ? const _Message(
                              icon: Icons.library_books_outlined,
                              text: 'No subjects yet.\nTap "Add subject" to create one,\ne.g. "Software Engineering".',
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.only(bottom: 96),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                childAspectRatio: 1.05,
                              ),
                              itemCount: subjects.length,
                              itemBuilder: (context, i) {
                                final s = subjects[i];
                                return SubjectCard(
                                  subject: s,
                                  topicCount: counts[s.id] ?? 0,
                                  onTap: () => _openSubject(s),
                                  onLongPress: () => _showSubjectOptions(s),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}
