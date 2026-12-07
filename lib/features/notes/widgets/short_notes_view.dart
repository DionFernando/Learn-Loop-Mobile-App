import 'package:flutter/material.dart';

class ShortNotesView extends StatelessWidget {
  const ShortNotesView({super.key, required this.markdown, required this.color});

  final String markdown;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    for (final rawLine in markdown.split('\n')) {
      final line = rawLine.trimRight();
      if (line.trim().isEmpty) continue;

      if (line.startsWith('## ')) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 14));
        children.add(Text(
          line.substring(3).trim(),
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: color),
        ));
        children.add(const SizedBox(height: 6));
      } else if (line.startsWith('- ')) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 7, right: 10),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
              ),
              Expanded(
                child: Text(line.substring(2).trim(), style: const TextStyle(fontSize: 14.5, height: 1.4)),
              ),
            ],
          ),
        ));
      } else {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(line.trim(), style: const TextStyle(fontSize: 14.5, height: 1.4)),
        ));
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
