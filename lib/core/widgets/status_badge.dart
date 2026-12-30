import 'package:flutter/material.dart';

import '../../app/theme.dart';

enum BadgeTone { success, warning, danger, info, neutral, primary }

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      BadgeTone.success => (AppTheme.successSoft, AppTheme.success),
      BadgeTone.warning => (AppTheme.warningSoft, AppTheme.warning),
      BadgeTone.danger => (AppTheme.dangerSoft, AppTheme.danger),
      BadgeTone.info => (AppTheme.infoSoft, AppTheme.info),
      BadgeTone.primary => (AppTheme.skyTint, AppTheme.royalBlue),
      BadgeTone.neutral => (const Color(0xFFF1F5F9), AppTheme.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
