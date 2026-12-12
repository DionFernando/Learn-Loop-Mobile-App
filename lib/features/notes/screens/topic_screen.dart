import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/progress_dialog.dart';
import '../../../models/note_page.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/ai_service.dart';
import '../../../services/data_service.dart';
import '../../../services/local_image_store.dart';
import '../../../services/ocr_service.dart';
import '../../quiz/screens/quiz_screen.dart';
import '../widgets/page_card.dart';
import 'notes_screen.dart';
import 'page_edit_screen.dart';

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
  late final Stream<List<NotePage>> _pages = widget.data.watchPages(widget.topicId);
  final _ocr = OcrService();
  final _ai = AiService();
  final _picker = ImagePicker();
  bool _busy = false;

  Color get _color => Color(widget.subject.colorValue);

  @override
  void dispose() {
    _ocr.dispose();
    super.dispose();
  }

  Future<void> _addNotes() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              subtitle: const Text('One page at a time'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              subtitle: const Text('Select several pages at once'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    List<XFile> files;
    try {
      if (source == ImageSource.camera) {
        final photo = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2000);
        files = photo == null ? [] : [photo];
      } else {
        files = await _picker.pickMultiImage(imageQuality: 85, maxWidth: 2000);
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Could not open ${source == ImageSource.camera ? 'camera' : 'gallery'}: $e');
      return;
    }
    if (files.isEmpty || !mounted) return;
    await _importImages(files);
  }

  Future<void> _importImages(List<XFile> files) async {
    setState(() => _busy = true);
    var added = 0, lowText = 0, failed = 0;

    await runWithProgress<void>(context, 'Preparing…', (message) async {
      for (var i = 0; i < files.length; i++) {
        message.value = 'Reading page ${i + 1} of ${files.length}…';
        String? savedPath;
        try {
          savedPath = await LocalImageStore.saveCopy(files[i].path);
          final text = await _ocr.extractText(savedPath);
          await widget.data.addPage(widget.topicId, text: text, localImagePath: savedPath, sync: false);
          added++;
          if (text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length < 15) lowText++;
        } catch (e) {
          failed++;
          await LocalImageStore.deleteQuietly(savedPath);
          debugPrint('Page import failed: $e');
        }
      }
      message.value = 'Saving…';
      await widget.data.syncTopicText(widget.topicId);
    });

    if (!mounted) return;
    setState(() => _busy = false);
    final parts = <String>['Added $added page${added == 1 ? '' : 's'}.'];
    if (lowText > 0) parts.add('$lowText with little text: try "Read with AI".');
    if (failed > 0) parts.add('$failed could not be read.');
    showSnack(context, parts.join(' '));
  }

  Future<void> _readPagesWithAi(List<NotePage> pages) async {
    final targets = pages.where((p) => p.looksLow && p.hasImage).toList();
    if (targets.isEmpty) {
      showSnack(context, 'No photos available to read again on this phone.');
      return;
    }
    setState(() => _busy = true);
    var done = 0;
    String? error;

    await runWithProgress<void>(context, 'Reading with AI…', (message) async {
      for (var i = 0; i < targets.length; i++) {
        message.value = 'Reading page ${pages.indexOf(targets[i]) + 1} with AI (${i + 1} of ${targets.length})…';
        try {
          final text = await _ai.readPageImage(targets[i].localImagePath!);
          await widget.data.updatePageText(widget.topicId, targets[i].id, text, source: 'ai');
          done++;
        } on AiFailure catch (e) {
          error = e.message;
          break;
        }
      }
    });

    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      await showErrorDialog(context, error!);
    } else {
      showSnack(context, 'AI read $done page${done == 1 ? '' : 's'}. Tap a page to check it.');
    }
  }

  Future<void> _generate(Topic topic) async {
    if (!topic.hasText) {
      showSnack(context, 'Add pages with readable text first.');
      return;
    }
    if (topic.hasNotes && !topic.notesOutdated) {
      final ok = await showConfirmDialog(
        context,
        title: 'Regenerate notes and quiz?',
        message: 'Your current short notes, summary and questions will be replaced.',
        confirmText: 'Regenerate',
        destructive: false,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final pack = await runWithProgress(
        context,
        'Creating short notes and quiz…\nThis can take up to a minute.',
        (message) async {
          final pack = await _ai.generateStudyPack(
            subjectName: widget.subject.name,
            topicName: topic.name,
            notes: topic.extractedText!,
          );
          message.value = 'Saving…';
          await widget.data.saveStudyPack(topic.id, pack);
          return pack;
        },
      );
      if (!mounted) return;
      showSnack(context, 'Notes ready with ${pack.questions.length} quiz questions.');
      _openNotes();
    } on AiFailure catch (e) {
      if (mounted) await showErrorDialog(context, e.message);
    } catch (e) {
      if (mounted) await showErrorDialog(context, 'Could not save the notes: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openNotes() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotesScreen(topicId: widget.topicId, subject: widget.subject, data: widget.data),
      ),
    );
  }

  void _startQuiz(Topic topic) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuizScreen(topic: topic, subject: widget.subject, data: widget.data),
      ),
    );
  }

  void _openPage(NotePage page, int number) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PageEditScreen(
          topicId: widget.topicId,
          page: page,
          pageNumber: number,
          data: widget.data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Topic?>(
      stream: _topic,
      builder: (context, topicSnap) {
        if (topicSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final topic = topicSnap.data;
        if (topic == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This topic no longer exists.')),
          );
        }

        return Scaffold(
          appBar: AppBar(title: Text(topic.name)),
          body: StreamBuilder<List<NotePage>>(
            stream: _pages,
            builder: (context, pageSnap) {
              if (pageSnap.hasError) {
                return Center(child: Text('Could not load pages.\n${pageSnap.error}', textAlign: TextAlign.center));
              }
              if (!pageSnap.hasData) return const Center(child: CircularProgressIndicator());
              final pages = pageSnap.data!;

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(Icons.menu_book_rounded, size: 18, color: _color),
                      label: Text(widget.subject.name),
                      backgroundColor: _color.withValues(alpha: 0.08),
                      side: BorderSide.none,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (pages.isEmpty) _emptyCard() else ..._pagesSection(topic, pages),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _emptyCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.photo_camera_outlined, size: 48, color: _color),
            const SizedBox(height: 12),
            const Text('No notes yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Add photos of your lecture notes or slides. LearnLoop reads the text '
              'and turns it into short notes, a summary and a quiz.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _color),
              onPressed: _busy ? null : _addNotes,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Add notes'),
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle get _outlined => OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  List<Widget> _pagesSection(Topic topic, List<NotePage> pages) {
    final totalWords = pages.fold<int>(0, (sum, p) => sum + p.wordCount);
    final lowPages = pages.where((p) => p.looksLow).toList();

    return [
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.description_outlined, color: _color),
                  const SizedBox(width: 8),
                  Text(
                    '${pages.length} page${pages.length == 1 ? '' : 's'} · $totalWords words',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (topic.hasNotes) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        topic.lastScore == null
                            ? 'Notes ready · ${topic.questionCount} quiz questions'
                            : 'Notes ready · last quiz ${(topic.lastScore! * 100).round()}%',
                      ),
                    ),
                  ],
                ),
                if (topic.notesOutdated) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Your pages changed after the notes were made. Regenerate to update them.',
                    style: TextStyle(fontSize: 13, color: Colors.orange.shade800),
                  ),
                ],
              ],
              if (lowPages.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${lowPages.length} page${lowPages.length == 1 ? ' has' : 's have'} very little text, '
                        'probably handwriting.',
                        style: TextStyle(fontSize: 13, color: Colors.orange.shade900),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _busy ? null : () => _readPagesWithAi(pages),
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('Read with AI'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (topic.hasNotes) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _color),
                  onPressed: (_busy || topic.questionCount == 0) ? null : () => _startQuiz(topic),
                  icon: const Icon(Icons.quiz_outlined),
                  label: Text('Start quiz (${topic.questionCount})'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: _outlined,
                  onPressed: _busy ? null : _openNotes,
                  icon: const Icon(Icons.notes_rounded),
                  label: const Text('View notes'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: _outlined,
                  onPressed: _busy ? null : () => _generate(topic),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Regenerate notes & quiz'),
                ),
              ] else
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _color),
                  onPressed: _busy ? null : () => _generate(topic),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Generate notes & quiz'),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: _outlined,
                onPressed: _busy ? null : _addNotes,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add more pages'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      const Text('Pages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      for (var i = 0; i < pages.length; i++) ...[
        PageCard(page: pages[i], pageNumber: i + 1, onTap: () => _openPage(pages[i], i + 1)),
        const SizedBox(height: 10),
      ],
    ];
  }
}
