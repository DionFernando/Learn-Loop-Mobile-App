import 'dart:io';

import 'package:flutter/material.dart';

import '../../../models/note_page.dart';

class PageCard extends StatelessWidget {
  const PageCard({
    super.key,
    required this.page,
    required this.pageNumber,
    required this.onTap,
  });

  final NotePage page;
  final int pageNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = page.text.trim().isEmpty ? 'No text found on this page.' : page.text.trim();

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 60,
                  height: 80,
                  child: page.hasImage
                      ? Image.file(File(page.localImagePath!), fit: BoxFit.cover, cacheWidth: 180)
                      : Container(
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image_not_supported_outlined, color: Colors.grey.shade500),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Page $pageNumber', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Text(
                          '${page.wordCount} words',
                          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                        ),
                        if (page.source == 'edited') ...[
                          const SizedBox(width: 6),
                          Icon(Icons.edit_note, size: 16, color: Colors.grey.shade600),
                        ],
                        if (page.source == 'ai') ...[
                          const SizedBox(width: 6),
                          Icon(Icons.auto_awesome, size: 15, color: Colors.grey.shade600),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade800, height: 1.3),
                    ),
                    if (page.looksLow) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange.shade800),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Little text found. Handwriting or a blurry photo?',
                              style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
