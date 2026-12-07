import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../models/note_page.dart';
import '../../../models/subject.dart';
import '../../../models/topic.dart';
import '../../../services/data_service.dart';
import '../../../services/local_image_store.dart';
import '../../../services/ocr_service.dart';
import '../widgets/page_card.dart';
import 'page_edit_screen.dart';

/// One topic: its pages of notes, and (from Step 4) its notes and quiz.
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
  final _picker = ImagePicker();
  bool _importing = false;

  Color get _color => Color(widget.subject.colorValue);

  @override
  void dispose() {
    _ocr.dispose();
    super.dispose();
  }

  // ---------- Adding pages ----------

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

  /// Saves each image on the phone, reads its text with ML Kit and adds it
  /// as a page. Shows progress while it works.
  Future<void> _importImages(List<XFile> files) async {
    setState(() => _importing = true);
    final progress = ValueNotifier<String>('Preparing…');
    final navigator = Navigator.of(context);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: progress,
                  builder: (context, value, child) => Text(value),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    var added = 0;
    var lowText = 0;
    var failed = 0;
    for (var i = 0; i < files.length; i++) {
      progress.value = 'Reading page ${i + 1} of ${files.length}…';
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

    progress.value = 'Saving…';
    try {
      await widget.data.syncTopicText(widget.topicId);
    } catch (e) {
      debugPrint('Sync failed: $e');
    }

    navigator.pop(); // close the progress dialog
    progress.dispose();
    if (!mounted) return;
    setState(() => _importing = false);

    final parts = <String>['Added $added page${added == 1 ? '' : 's'}.'];
    if (lowText > 0) parts.add('$lowText with little text: check or correct them.');
    if (failed > 0) parts.add('$failed could not be read.');
    showSnack(context, parts.join(' '));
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

  // ---------- UI ----------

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
                  if (pages.isEmpty) _emptyCard() else ..._pagesSection(pages),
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
              onPressed: _importing ? null : _addNotes,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Add notes'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _pagesSection(List<NotePage> pages) {
    final totalWords = pages.fold<int>(0, (sum, p) => sum + p.wordCount);
    final lowCount = pages.where((p) => p.looksLow).length;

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
              if (lowCount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '$lowCount page${lowCount == 1 ? ' has' : 's have'} very little text. '
                  'Tap a page to check it.',
                  style: TextStyle(fontSize: 13, color: Colors.orange.shade800),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _color),
                onPressed: () => showSnack(context, 'AI notes and quizzes are added in Step 4.'),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generate notes & quiz'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _importing ? null : _addNotes,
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
