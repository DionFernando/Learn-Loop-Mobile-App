import 'package:flutter/material.dart';

enum OptionState { normal, selected, correct, wrong, faded }

class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.letter,
    required this.text,
    required this.state,
    required this.color,
    this.onTap,
  });

  final String letter;
  final String text;
  final OptionState state;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final green = Colors.green.shade700;
    final red = Colors.red.shade700;

    final (Color border, Color fill, Color badge, IconData? icon) = switch (state) {
      OptionState.normal => (Colors.grey.shade300, Colors.white, Colors.grey.shade500, null),
      OptionState.selected => (color, color.withValues(alpha: 0.08), color, null),
      OptionState.correct => (green, Colors.green.shade50, green, Icons.check_circle),
      OptionState.wrong => (red, Colors.red.shade50, red, Icons.cancel),
      OptionState.faded => (Colors.grey.shade200, Colors.white, Colors.grey.shade400, null),
    };

    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: state == OptionState.normal ? 1 : 1.8),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: state == OptionState.normal || state == OptionState.faded ? Colors.transparent : badge,
                  shape: BoxShape.circle,
                  border: Border.all(color: badge, width: 1.5),
                ),
                child: Text(
                  letter,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: state == OptionState.normal || state == OptionState.faded ? badge : Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: state == OptionState.faded ? Colors.grey.shade500 : Colors.black87,
                  ),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: 8),
                Icon(icon, color: badge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
