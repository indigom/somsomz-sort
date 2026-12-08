import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../../game/crane/crane_motion.dart';
import '../../game/layout/capsule_board_layout.dart';
import '../../game/level_config.dart';
import '../../game/models/game_state.dart';
import '../assets/crane_art.dart';
import '../theme.dart';
import '../widgets/capsule_widget.dart';
import '../widgets/crane_overlay.dart';
import '../widgets/game_dialogs.dart';
import '../widgets/rocket_panel.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  LevelOutcome? _handledOutcome;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<GameController>();
    final state = controller.state;

    if (state == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowOutcome(context, controller, state);
    });

    final mm = (state.timerSecondsRemaining ~/ 60).toString().padLeft(2, '0');
    final ss = (state.timerSecondsRemaining % 60).toString().padLeft(2, '0');
    final animating = controller.isCraneAnimating;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0B132B),
              Color(0xFF1C2541),
              Color(0xFF243B55),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      color: MagicSortTheme.starlight,
                    ),
                    Text(
                      '레벨 ${state.level}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: MagicSortTheme.starlight,
                      ),
                    ),
                    const Spacer(),
                    _TimerChip(
                      label: '$mm:$ss',
                      danger: state.villainProgress > 0.75,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _ActionChip(
                      icon: Icons.undo,
                      label: '되돌리기',
                      enabled:
                          state.undoAvailable && state.isPlaying && !animating,
                      onTap: controller.undo,
                    ),
                    const SizedBox(width: 10),
                    _ActionChip(
                      icon: Icons.refresh,
                      label: '다시하기',
                      enabled: true,
                      onTap: () {
                        _handledOutcome = null;
                        controller.restartLevel();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final rocketW =
                          (constraints.maxWidth * 0.22).clamp(72.0, 96.0);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _CapsuleBoard(
                              state: state,
                              controller: controller,
                            ),
                          ),
                          const SizedBox(width: 4),
                          RocketPanel(
                            width: rocketW,
                            loadedCount: state.loadedCount,
                            targetCount: state.targetLoadCount,
                            villainProgress: state.villainProgress,
                            launching: state.isWon,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _maybeShowOutcome(
    BuildContext context,
    GameController controller,
    GameState state,
  ) {
    if (state.isPlaying) {
      _handledOutcome = null;
      return;
    }
    if (_handledOutcome == state.outcome) return;
    _handledOutcome = state.outcome;

    if (state.isWon) {
      showSuccessDialog(
        context: context,
        onReplay: () {
          _handledOutcome = null;
          controller.restartLevel();
        },
        onNext: () {
          final next = state.level + 1;
          if (next > LevelConfig.totalLevels) {
            Navigator.of(context).pop();
            return;
          }
          _handledOutcome = null;
          controller.startLevel(next);
        },
      );
    } else if (state.outcome == LevelOutcome.failedTimeout) {
      showFailDialog(
        context: context,
        reason: '시간이 다 되었습니다. 악당들이 로켓에 도착했습니다!',
        onRetry: () {
          _handledOutcome = null;
          controller.restartLevel();
        },
        onExit: () => Navigator.of(context).pop(),
      );
    } else if (state.outcome == LevelOutcome.failedDeadEnd) {
      showFailDialog(
        context: context,
        reason: '더 이상 옮길 수 있는 이동이 없습니다.',
        onRetry: () {
          _handledOutcome = null;
          controller.restartLevel();
        },
        onExit: () => Navigator.of(context).pop(),
      );
    }
  }
}

class _CapsuleBoard extends StatelessWidget {
  const _CapsuleBoard({
    required this.state,
    required this.controller,
  });

  final GameState state;
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = Size(constraints.maxWidth, constraints.maxHeight);
        final count = state.capsules.length;
        final metrics = computeCapsuleBoardLayout(
          capsuleCount: count,
          maxWidth: boardSize.width,
          maxHeight: boardSize.height,
        );
        final split = metrics.split;
        final fillCounts = [
          for (final c in state.capsules) c.characters.length,
        ];
        final anchors = computeCapsuleAnchors(
          capsuleCount: count,
          metrics: metrics,
          boardSize: boardSize,
          fillCounts: fillCounts,
        );

        final transfer = controller.craneTransfer;
        final hideSourceTop =
            transfer != null && transfer.grabbed && !transfer.released;

        List<Widget> rowChildren(int start, int length) {
          return [
            for (var i = 0; i < length; i++) ...[
              if (i > 0) SizedBox(width: metrics.gap),
              CapsuleWidget(
                capsule: state.capsules[start + i],
                selected: state.selectedIndex == start + i,
                width: metrics.capsuleWidth,
                height: metrics.capsuleHeight,
                characterSize: metrics.characterSize,
                hideTopCharacter:
                    hideSourceTop && transfer.from == start + i,
                onTap: () => controller.tapCapsule(start + i),
              ),
            ],
          ];
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Full-width centered rows.
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (split.topCount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: rowChildren(0, split.topCount),
                  ),
                if (split.bottomCount > 0) ...[
                  SizedBox(height: metrics.gap),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: rowChildren(split.topCount, split.bottomCount),
                  ),
                ],
              ],
            ),
            if (transfer != null &&
                transfer.from < anchors.length &&
                transfer.to < anchors.length)
              Positioned.fill(
                child: CraneOverlay(
                  key: ValueKey(
                    'crane-${transfer.from}-${transfer.to}-'
                    '${identityHashCode(transfer)}',
                  ),
                  sourceGrab: anchors[transfer.from].grabPoint,
                  targetGrab: _targetGrabPoint(
                    anchors[transfer.to],
                    fillCounts[transfer.to],
                    metrics,
                    released: transfer.released,
                  ),
                  boardSize: boardSize,
                  cargoType: transfer.type,
                  characterSize: metrics.characterSize,
                  // Swap to CraneArt.bundled once assets/crane/*.png are ready.
                  art: CraneArt.placeholder,
                  onGrabbed: controller.markCraneGrabbed,
                  onRelease: controller.commitCraneRelease,
                  onCompleted: controller.completeCraneAnimation,
                ),
              ),
          ],
        );
      },
    );
  }

  /// After release the target has one more character; aim at the new top slot.
  Offset _targetGrabPoint(
    CapsuleAnchor anchor,
    int fillBeforeRelease,
    CapsuleBoardMetrics metrics, {
    required bool released,
  }) {
    final fill = (released ? fillBeforeRelease : fillBeforeRelease + 1)
        .clamp(1, 4);
    final padTop = (metrics.capsuleHeight * 0.05).clamp(4.0, 10.0);
    final padBottom = (metrics.capsuleHeight * 0.04).clamp(4.0, 8.0);
    final slotH = (metrics.capsuleHeight - padTop - padBottom) / 4;
    final occupiedFromTop = 4 - fill;
    final grabY =
        anchor.origin.dy + padTop + occupiedFromTop * slotH + slotH * 0.5;
    return Offset(anchor.center.dx, grabY);
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.label, required this.danger});

  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: danger
            ? MagicSortTheme.danger.withValues(alpha: 0.25)
            : Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: danger ? MagicSortTheme.danger : Colors.white24,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.timer_outlined,
            size: 16,
            color: danger ? MagicSortTheme.danger : MagicSortTheme.starlight,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: danger ? MagicSortTheme.danger : MagicSortTheme.starlight,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: Material(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 18, color: MagicSortTheme.starlight),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: MagicSortTheme.starlight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
