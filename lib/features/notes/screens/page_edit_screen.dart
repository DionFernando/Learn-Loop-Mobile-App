import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../models/note_page.dart';
import '../../../services/data_service.dart';

/// Shows a page's photo and lets the student correct the extracted text.
class PageEditScreen extends StatefulWidget {
  const PageEditScreen({
    super.key,
    required this.topicId,
    required this.page,
    required this.pageNumber,
    required this.data,
  });

  final String topicId;
  final NotePage page;
  final int pageNumber;
  final DataService data;

  @override
  State<PageEditScreen> createState() => _PageEditScreenState();
}

class _PageEditScreenState extends State<PageEditScreen> {
  late final TextEditingController _controller = TextEditingController(text: widget.page.text);
  bool _saving = false;

  bool get _dirty => _controller.text != widget.page.text;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.data.updatePageText(widget.topicId, widget.page.id, _controller.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete page ${widget.pageNumber}?',
      message: 'The photo and its text will be removed from this topic.',
    );
    if (!ok) return;
    await widget.data.deletePage(widget.topicId, widget.page);
    if (mounted) Navigator.of(context).pop();
  }

  void _viewFullImage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.file(File(widget.page.localImagePath!)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard changes?',
          message: 'Your edits to this page have not been saved.',
          confirmText: 'Discard',
        );
        if (discard && context.mounted) {
          _controller.text = widget.page.text; // makes canPop true
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Page ${widget.pageNumber}'),
          actions: [
            IconButton(
              tooltip: 'Delete page',
              icon: const Icon(Icons.delete_outline),
              onPressed: _saving ? null : _delete,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (widget.page.hasImage)
                GestureDetector(
                  onTap: _viewFullImage,
                  child: Container(
                    height: 200,
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(File(widget.page.localImagePath!), fit: BoxFit.contain, cacheWidth: 900),
                        const Positioned(
                          right: 8,
                          bottom: 8,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.zoom_in, color: Colors.white, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Text('Extracted text', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(
                      'Check and correct any mistakes',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _controller,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    style: const TextStyle(fontSize: 14.5, height: 1.4),
                    decoration: const InputDecoration(hintText: 'No text was found. You can type it here.'),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: (_dirty && !_saving) ? _save : null,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Text('Save changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
