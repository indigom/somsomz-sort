import 'package:flutter/material.dart';

import '../../ranking/format_clear_time.dart';
import '../theme.dart';

/// Compact outcome sheet anchored bottom-left so the right-side rocket
/// launch / villain track stays visible behind a light barrier.
Future<void> showSuccessDialog({
  required BuildContext context,
  required VoidCallback onNext,
  required VoidCallback onReplay,
  int? clearSeconds,
}) {
  return _showOutcomeSheet(
    context: context,
    title: '레벨 클리어! 🚀',
    body: [
      '모든 캡슐이 로켓에 실렸습니다. 발사 준비 완료!',
      if (clearSeconds != null) '클리어 시간 ${formatClearTime(clearSeconds)}',
    ].join('\n'),
    titleColor: MagicSortTheme.starlight,
    secondaryLabel: '다시하기',
    primaryLabel: '다음 레벨',
    onSecondary: onReplay,
    onPrimary: onNext,
  );
}

Future<void> showFailDialog({
  required BuildContext context,
  required String reason,
  required VoidCallback onRetry,
  required VoidCallback onExit,
}) {
  return _showOutcomeSheet(
    context: context,
    title: '실패',
    body: reason,
    titleColor: MagicSortTheme.danger.withValues(alpha: 0.95),
    secondaryLabel: '레벨 선택',
    primaryLabel: '다시하기',
    onSecondary: onExit,
    onPrimary: onRetry,
  );
}

Future<void> _showOutcomeSheet({
  required BuildContext context,
  required String title,
  required String body,
  required Color titleColor,
  required String secondaryLabel,
  required String primaryLabel,
  required VoidCallback onSecondary,
  required VoidCallback onPrimary,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    builder: (ctx) {
      final width = MediaQuery.sizeOf(ctx).width;
      // Leave a wide corridor for the rocket panel (~72–96) + margin.
      final sheetWidth = (width - 120).clamp(168.0, 248.0);

      return Align(
        alignment: Alignment.bottomLeft,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 108, 14),
            child: Material(
              color: const Color(0xFF152238),
              elevation: 8,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sheetWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: const TextStyle(
                          color: MagicSortTheme.starlight,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              onSecondary();
                            },
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                            child: Text(
                              secondaryLabel,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          const Spacer(),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              onPrimary();
                            },
                            style: ElevatedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Text(primaryLabel),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
