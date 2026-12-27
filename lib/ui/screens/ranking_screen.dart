import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ranking/format_clear_time.dart';
import '../../ranking/ranking_api.dart';
import '../../ranking/ranking_controller.dart';
import '../theme.dart';
import '../widgets/ranking_dialogs.dart';
import '../widgets/space_background.dart';

class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<RankingController>().refresh());
    });
  }

  Future<void> _register() async {
    final ranking = context.read<RankingController>();
    final code = await showRegisterDialog(
      context,
      onRegister: ranking.register,
    );
    if (code == null || !mounted) return;
    await showRecoveryCodeDialog(context, code: code, justRegistered: true);
  }

  Future<void> _restore() async {
    final ranking = context.read<RankingController>();
    final restored = await showRestoreDialog(
      context,
      replacesPlayer: ranking.isRegistered,
      onRestore: ranking.restore,
    );
    if (!restored || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${ranking.nickname} 님의 기록을 불러왔습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ranking = context.watch<RankingController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('랭킹'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '새로고침',
            onPressed: ranking.isRefreshing ? null : ranking.refresh,
          ),
        ],
      ),
      body: SpaceBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: ranking.isRegistered
                        ? _MyCard(
                            ranking: ranking,
                            onShowCode: () => showRecoveryCodeDialog(
                              context,
                              code: ranking.recoveryCode!,
                            ),
                            onRestore: _restore,
                          )
                        : _JoinCard(
                            onRegister: _register,
                            onRestore: _restore,
                          ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: MagicSortTheme.spaceNavy.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '높은 레벨 우선, 같은 레벨은 최고 기록 합계가 짧은 순\n'
                      '기록이 없는 레벨은 제한 시간으로 계산합니다.',
                      style: TextStyle(
                        color: MagicSortTheme.starlight,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                  Expanded(child: _buildList(ranking)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(RankingController ranking) {
    final players = ranking.players;
    if (players == null) {
      final error = ranking.error;
      if (error == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return _Message(
        text: error.message,
        action: OutlinedButton(
          onPressed: ranking.refresh,
          child: const Text('다시 시도'),
        ),
      );
    }
    final me = ranking.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranking.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              error.message,
              style: const TextStyle(color: MagicSortTheme.accent, fontSize: 13),
            ),
          ),
        Expanded(
          child: players.isEmpty
              ? const _Message(text: '아직 등록된 기록이 없습니다.\n첫 번째 주인공이 되어 보세요!')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: players.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, index) {
                    final entry = players[index];
                    return _RankRow(
                      entry: entry,
                      isMe: me != null &&
                          me.rank == entry.rank &&
                          me.nickname == entry.nickname,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MagicSortTheme.starlight,
                height: 1.5,
              ),
            ),
            if (action case final action?) ...[
              const SizedBox(height: 16),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MagicSortTheme.deepSpace.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: MagicSortTheme.accent.withValues(alpha: 0.6)),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _JoinCard extends StatelessWidget {
  const _JoinCard({required this.onRegister, required this.onRestore});

  final VoidCallback onRegister;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '닉네임을 등록하면 랭킹에 참여합니다.\n지금까지 깬 레벨도 함께 올라갑니다.',
            textAlign: TextAlign.center,
            style: TextStyle(color: MagicSortTheme.starlight, height: 1.4),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onRegister,
            child: const Text('닉네임 등록'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onRestore,
            child: const Text('복구 코드로 기록 불러오기'),
          ),
        ],
      ),
    );
  }
}

class _MyCard extends StatelessWidget {
  const _MyCard({
    required this.ranking,
    required this.onShowCode,
    required this.onRestore,
  });

  final RankingController ranking;
  final VoidCallback onShowCode;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final me = ranking.profile;
    final rank = me?.rank;
    final summary = switch (me) {
      null => ranking.isRefreshing ? '기록을 불러오는 중입니다.' : '아직 서버에 올리지 못했습니다.',
      PlayerProfile(rank: null) => '레벨을 하나 깨면 순위가 나옵니다.',
      _ => '레벨 ${me.topLevel} · ${formatClearTime(me.totalSeconds)}',
    };
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ranking.nickname ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MagicSortTheme.starlight,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summary,
                      style: TextStyle(
                        color: MagicSortTheme.starlight.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              if (rank != null)
                Text(
                  '$rank위',
                  style: const TextStyle(
                    color: MagicSortTheme.accent,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: onRestore,
                child: const Text('다른 기록 불러오기'),
              ),
              TextButton(
                onPressed: onShowCode,
                child: const Text('복구 코드 보기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.entry, required this.isMe});

  final RankingEntry entry;
  final bool isMe;

  static const _medals = [
    Color(0xFFFFD166),
    Color(0xFFCFD8DC),
    Color(0xFFE0A071),
  ];

  @override
  Widget build(BuildContext context) {
    final rankColor = entry.rank <= _medals.length
        ? _medals[entry.rank - 1]
        : MagicSortTheme.starlight.withValues(alpha: 0.7);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: MagicSortTheme.deepSpace.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMe ? MagicSortTheme.accent : Colors.white12,
          width: isMe ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${entry.rank}',
                style: TextStyle(
                  color: rankColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              isMe ? '${entry.nickname} (나)' : entry.nickname,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MagicSortTheme.starlight,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '레벨 ${entry.topLevel}',
            style: const TextStyle(
              color: MagicSortTheme.starlight,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              formatClearTime(entry.totalSeconds),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: MagicSortTheme.starlight.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
