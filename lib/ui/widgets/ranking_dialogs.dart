import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ranking/ranking_api.dart';
import '../theme.dart';

/// Asks for a nickname. Returns the recovery code once registered.
Future<String?> showRegisterDialog(
  BuildContext context, {
  required Future<String> Function(String nickname) onRegister,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _InputDialog(
      title: '닉네임 등록',
      body: '랭킹에 표시할 이름을 정해 주세요. 모두에게 보이니 실명이나 연락처는 쓰지 마세요.',
      hint: '2~12자',
      actionLabel: '등록',
      maxLength: 12,
      onSubmit: onRegister,
    ),
  );
}

/// Asks for a recovery code. Returns true once the player is restored.
Future<bool> showRestoreDialog(
  BuildContext context, {
  required bool replacesPlayer,
  required Future<void> Function(String code) onRestore,
}) async {
  final restored = await showDialog<bool>(
    context: context,
    builder: (_) => _InputDialog(
      title: '기록 불러오기',
      body: replacesPlayer
          ? '이 기기의 기록이 불러온 기록으로 바뀝니다. 지금 닉네임으로 다시 돌아오려면 현재 복구 코드를 먼저 저장해 두세요.'
          : '등록할 때 받은 복구 코드를 입력하면 닉네임과 기록이 돌아옵니다.',
      hint: 'XXXX-XXXX-XXXX',
      actionLabel: '불러오기',
      maxLength: 20,
      capitalization: TextCapitalization.characters,
      onSubmit: (code) async {
        await onRestore(code);
        return true;
      },
    ),
  );
  return restored ?? false;
}

class _InputDialog<T> extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.body,
    required this.hint,
    required this.actionLabel,
    required this.maxLength,
    required this.onSubmit,
    this.capitalization = TextCapitalization.none,
  });

  final String title;
  final String body;
  final String hint;
  final String actionLabel;
  final int maxLength;
  final TextCapitalization capitalization;
  final Future<T> Function(String value) onSubmit;

  @override
  State<_InputDialog<T>> createState() => _InputDialogState<T>();
}

class _InputDialogState<T> extends State<_InputDialog<T>> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _input.text.trim();
    if (_busy || value.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.onSubmit(value);
      if (mounted) Navigator.of(context).pop(result);
    } on RankingException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Leaving mid-request would drop the only showing of a new recovery code.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.body, style: const TextStyle(height: 1.4)),
            const SizedBox(height: 16),
            TextField(
              controller: _input,
              autofocus: true,
              enabled: !_busy,
              maxLength: widget.maxLength,
              textCapitalization: widget.capitalization,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: widget.hint,
                errorText: _error,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          ElevatedButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.actionLabel),
          ),
        ],
      ),
    );
  }
}

Future<void> showRecoveryCodeDialog(
  BuildContext context, {
  required String code,
  bool justRegistered = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !justRegistered,
    builder: (_) => _RecoveryCodeDialog(
      code: code,
      justRegistered: justRegistered,
    ),
  );
}

class _RecoveryCodeDialog extends StatefulWidget {
  const _RecoveryCodeDialog({required this.code, required this.justRegistered});

  final String code;
  final bool justRegistered;

  @override
  State<_RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

class _RecoveryCodeDialogState extends State<_RecoveryCodeDialog> {
  String? _copyResult;

  Future<void> _copy() async {
    String result;
    try {
      await Clipboard.setData(ClipboardData(text: widget.code));
      result = '복사했습니다. 메모장이나 메신저에 붙여 넣어 두세요.';
    } catch (_) {
      result = '복사하지 못했습니다. 코드를 직접 적어 두세요.';
    }
    if (mounted) setState(() => _copyResult = result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.justRegistered ? '복구 코드를 저장하세요' : '복구 코드'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '기기를 바꾸거나 브라우저 데이터를 지웠을 때, 이 코드로 닉네임과 기록을 되찾습니다.',
            style: TextStyle(height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MagicSortTheme.accent),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SelectableText(
                widget.code,
                style: const TextStyle(
                  color: MagicSortTheme.starlight,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _copy,
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('복사'),
          ),
          if (_copyResult case final result?) ...[
            const SizedBox(height: 8),
            Text(
              result,
              style: const TextStyle(
                color: MagicSortTheme.success,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '코드를 잃어버리면 기록을 되찾을 수 없고, 같은 닉네임도 다시 쓸 수 없습니다. 이 코드를 아는 사람은 내 기록을 쓸 수 있으니 다른 사람에게 보여주지 마세요.',
            style: TextStyle(
              color: MagicSortTheme.starlight.withValues(alpha: 0.75),
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.justRegistered ? '저장했어요' : '닫기'),
        ),
      ],
    );
  }
}
