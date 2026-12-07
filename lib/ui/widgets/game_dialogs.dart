import 'package:flutter/material.dart';

import '../theme.dart';

Future<void> showSuccessDialog({
  required BuildContext context,
  required VoidCallback onNext,
  required VoidCallback onReplay,
}) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('레벨 클리어! 🚀'),
      content: const Text('모든 캡슐이 로켓에 실렸습니다. 발사 준비 완료!'),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onReplay();
          },
          child: const Text('다시하기'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onNext();
          },
          child: const Text('다음 레벨'),
        ),
      ],
    ),
  );
}

Future<void> showFailDialog({
  required BuildContext context,
  required String reason,
  required VoidCallback onRetry,
  required VoidCallback onExit,
}) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(
        '실패',
        style: TextStyle(color: MagicSortTheme.danger.withValues(alpha: 0.95)),
      ),
      content: Text(reason),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onExit();
          },
          child: const Text('레벨 선택'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onRetry();
          },
          child: const Text('다시하기'),
        ),
      ],
    ),
  );
}
