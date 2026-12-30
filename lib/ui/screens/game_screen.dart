import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../../game/crane/crane_motion.dart';
import '../../game/fx/capsule_load_fx.dart';
import '../../game/layout/capsule_board_layout.dart';
import '../../game/layout/capsule_character_stack.dart';
import '../../game/layout/playfield_layout.dart';
import '../../game/level_config.dart';
import '../../game/models/game_state.dart';
import '../assets/capsule_art.dart';
import '../assets/crane_art.dart';
import '../assets/rocket_art.dart';
import '../theme.dart';
import '../widgets/capsule_tube_art.dart';
import '../widgets/capsule_widget.dart';
import '../widgets/character_jump_overlay.dart';
import '../widgets/crane_overlay.dart';
import '../widgets/game_dialogs.dart';
import '../widgets/rocket_panel.dart';
import '../widgets/space_background.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  LevelOutcome? _handledOutcome;
  final GlobalKey _playfieldKey = GlobalKey();
  final GlobalKey _rocketKey = GlobalKey();

  /// Hatch in playfield-local coordinates.
  Offset _hatchInPlayfield() {
    final playfieldCtx = _playfieldKey.currentContext;
    final rocketCtx = _rocketKey.currentContext;
    if (playfieldCtx == null || rocketCtx == null) return Offset.zero;
    final playfieldBox = playfieldCtx.findRenderObject() as RenderBox?;
    final rocketBox = rocketCtx.findRenderObject() as RenderBox?;
    if (playfieldBox == null ||
        rocketBox == null ||
        !playfieldBox.hasSize ||
        !rocketBox.hasSize) {
      return Offset.zero;
    }
    final local = RocketPanel.hatchLocalOffset(
      panelWidth: rocketBox.size.width,
      panelHeight: rocketBox.size.height,
      art: RocketArt.bundled,
    );
    final global = rocketBox.localToGlobal(local);
    return playfieldBox.globalToLocal(global);
  }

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
    final locked = controller.isBoardLocked;

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (_) => controller.noteUserGesture(),
        child: SpaceBackground(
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
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _LevelLabel(level: state.level),
                          ),
                        ),
                      ),
                      _TimerChip(
                        label: '$mm:$ss',
                        danger: state.villainProgress > 0.75,
                      ),
                      IconButton(
                        tooltip: controller.soundEnabled ? '소리 끄기' : '소리 켜기',
                        onPressed: controller.toggleSound,
                        icon: Icon(
                          controller.soundEnabled
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          color: MagicSortTheme.starlight,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _ActionChip(
                        icon: Icons.undo,
                        label: '되돌리기',
                        enabled: state.undoAvailable &&
                            state.isPlaying &&
                            !locked &&
                            !controller.isAwaitingClearPresentation,
                        onTap: controller.undo,
                      ),
                      _ActionChip(
                        icon: Icons.refresh,
                        label: '다시하기',
                        enabled: !locked,
                        onTap: () {
                          _handledOutcome = null;
                          controller.restartLevel();
                        },
                      ),
                      _ActionChip(
                        icon: Icons.shuffle,
                        label: '섞기',
                        enabled: controller.canShuffle,
                        onTap: controller.shuffleBoard,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    child: _Playfield(
                      key: _playfieldKey,
                      rocketKey: _rocketKey,
                      state: state,
                      controller: controller,
                      hatchInPlayfield: _hatchInPlayfield,
                    ),
                  ),
                ),
              ],
            ),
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
    // Defer clear dialog until the last haul FX finishes.
    if (state.isPlaying || controller.isAwaitingClearPresentation) {
      if (state.isPlaying) _handledOutcome = null;
      return;
    }
    if (_handledOutcome == state.outcome) return;
    _handledOutcome = state.outcome;

    if (state.isWon) {
      unawaited(controller.sfx.playMissionSuccess());
      showSuccessDialog(
        context: context,
        clearSeconds: state.elapsedSeconds,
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
      unawaited(controller.sfx.playMissionFailed());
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
      unawaited(controller.sfx.playMissionFailed());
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

class _Playfield extends StatefulWidget {
  const _Playfield({
    super.key,
    required this.rocketKey,
    required this.state,
    required this.controller,
    required this.hatchInPlayfield,
  });

  final GlobalKey rocketKey;
  final GameState state;
  final GameController controller;
  final Offset Function() hatchInPlayfield;

  @override
  State<_Playfield> createState() => _PlayfieldState();
}

class _PlayfieldState extends State<_Playfield> {
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final controller = widget.controller;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldSize = Size(constraints.maxWidth, constraints.maxHeight);
        final split = computePlayfieldSplit(totalWidth: fieldSize.width);
        final boardSize = Size(split.boardWidth, fieldSize.height);

        final count = state.capsules.length;
        final capacity = state.capsules.isNotEmpty
            ? state.capsules.first.capacity
            : capsuleCapacityForLevel(state.level);
        final metrics = computeCapsuleBoardLayout(
          capsuleCount: count,
          maxWidth: boardSize.width,
          maxHeight: boardSize.height,
          capacity: capacity,
        );
        final rowSplit = metrics.split;
        final fillCounts = [
          for (final c in state.capsules) c.characters.length,
        ];
        final anchors = computeCapsuleAnchors(
          capsuleCount: count,
          metrics: metrics,
          boardSize: boardSize,
          fillCounts: fillCounts,
          capacity: capacity,
        );

        final jump = controller.characterJump;
        final loadFx = controller.loadFx;
        // Hide capsule on board once claw has grabbed it.
        final hideHauledIndex = loadFx != null &&
                loadFx.phase == CapsuleLoadPhase.hauling &&
                loadFx.grabbed
            ? loadFx.index
            : null;

        // Celebrate → haul is scheduled by [GameController], not from build.

        List<Widget> rowChildren(int start, int length) {
          return [
            for (var i = 0; i < length; i++) ...[
              if (i > 0) SizedBox(width: metrics.gap),
              Builder(
                builder: (_) {
                  final idx = start + i;
                  final capsule = state.capsules[idx];
                  final hideForHaul = hideHauledIndex == idx;
                  final hideJumpCount =
                      jump != null && jump.to == idx ? jump.count : 0;
                  // Surprise is a selection tell: tapped capsule shows shocked
                  // faces on the liftable top-run until deselect / pour.
                  // Completed capsules keep celebrate smile through crane haul.
                  final selected = state.selectedIndex == idx;
                  final showSurprise = selected;
                  return Opacity(
                    opacity: hideForHaul ? 0 : 1,
                    child: CapsuleWidget(
                      key: ValueKey(
                        'board-cap-$idx-'
                        '${showSurprise ? 'surprise' : capsule.isComplete ? 'smile' : 'idle'}',
                      ),
                      capsule: capsule,
                      selected: selected,
                      activated: capsule.isComplete && !showSurprise,
                      surprised: showSurprise,
                      rejecting: controller.rejectTargetIndex == idx,
                      rejectPulse: controller.rejectPulse,
                      landing: controller.landTargetIndex == idx,
                      landPulse: controller.landPulse,
                      width: metrics.capsuleWidth,
                      height: metrics.capsuleHeight,
                      characterSize: metrics.characterSize,
                      hideTopCount: hideJumpCount,
                      art: CapsuleArt.placeholder,
                      onTap: () => controller.tapCapsule(idx),
                    ),
                  );
                },
              ),
            ],
          ];
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: split.boardWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (rowSplit.topCount > 0)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: rowChildren(0, rowSplit.topCount),
                            ),
                          if (rowSplit.bottomCount > 0) ...[
                            SizedBox(height: metrics.gap),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: rowChildren(
                                rowSplit.topCount,
                                rowSplit.bottomCount,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (jump != null &&
                          jump.from < anchors.length &&
                          jump.to < anchors.length)
                        Positioned.fill(
                          child: CharacterJumpOverlay(
                            key: ValueKey(
                              'jump-${jump.from}-${jump.to}-'
                              '${jump.count}-${identityHashCode(jump)}',
                            ),
                            type: jump.type,
                            count: jump.count,
                            from: anchors[jump.from].grabPoint,
                            to: _targetGrabPoint(
                              anchors[jump.to],
                              fillCounts[jump.to],
                              metrics,
                              capacity,
                            ),
                            size: metrics.characterSize,
                            slotSpacing:
                                metrics.capsuleHeight / capacity,
                            onCompleted: controller.completeCharacterJump,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: split.gap),
                RocketPanel(
                  key: widget.rocketKey,
                  level: state.level,
                  width: split.rocketWidth,
                  loadedCount: state.loadedCount,
                  targetCount: state.targetLoadCount,
                  villainProgress: state.villainProgress,
                  // Fly off only after the last haul finishes + short beat
                  // (controller sets isWon then). Pending-win alone keeps
                  // the rocket on the pad while cargo is still arriving.
                  launching: state.isWon,
                  art: RocketArt.bundled,
                ),
              ],
            ),
            // Crane is always visible (idle at home); haul job optional.
            Positioned.fill(
              child: CraneOverlay(
                fieldSize: fieldSize,
                capsuleWidth: metrics.capsuleWidth,
                art: CraneArt.bundled,
                haulKey: loadFx != null &&
                        loadFx.phase == CapsuleLoadPhase.hauling
                    ? identityHashCode(loadFx)
                    : null,
                haul: loadFx != null &&
                        loadFx.phase == CapsuleLoadPhase.hauling &&
                        loadFx.index < anchors.length
                    ? CraneHaulJob(
                        sourceGrab: anchors[loadFx.index].liftPoint,
                        targetGrab: widget.hatchInPlayfield(),
                        capsule: loadFx.capsule,
                        capsuleWidth: metrics.capsuleWidth,
                        capsuleHeight: metrics.capsuleHeight,
                        characterSize: metrics.characterSize,
                        onGrabbed: controller.markLoadFxGrabbed,
                        onRelease: controller.commitLoadFxRelease,
                        onCompleted: controller.completeLoadFx,
                      )
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }

  Offset _targetGrabPoint(
    CapsuleAnchor anchor,
    int fillAfterMove,
    CapsuleBoardMetrics metrics,
    int capacity,
  ) {
    final slots = capacity.clamp(1, 12);
    final fill = fillAfterMove.clamp(1, slots);
    final outerPad = (metrics.capsuleHeight * 0.02).clamp(2.0, 6.0);
    final padX = (metrics.capsuleWidth * 0.1).clamp(3.0, 6.0);
    final contentW = metrics.capsuleWidth - 2 * padX;
    final contentH = metrics.capsuleHeight - 2 * outerPad;
    final chrome = CapsuleTubeArt.chromeInsets(
      width: contentW,
      height: contentH,
      forRasterArt: false,
    );
    final stack = computeCapsuleCharacterStack(
      contentWidth: contentW,
      contentHeight: contentH,
      chrome: chrome,
      capacity: slots,
      characterSizeHint: metrics.characterSize,
    );
    final contentTop = anchor.origin.dy + outerPad;
    final grabY = contentTop + stack.centerYFromContentTop(fill - 1, fill);
    return Offset(anchor.center.dx, grabY);
  }
}

class _LevelLabel extends StatelessWidget {
  const _LevelLabel({required this.level});

  final int level;

  static const _fillStyle = TextStyle(
    fontFamily: 'Lemon',
    fontSize: 20,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) {
    final label = 'Level $level';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Lemon',
              fontSize: 20,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 8
                ..strokeJoin = StrokeJoin.round
                ..color = const Color(0xFFFF8C8C),
            ),
          ),
          Text(label, style: _fillStyle),
        ],
      ),
    );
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
            ? MagicSortTheme.danger.withValues(alpha: 0.35)
            : Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: danger ? MagicSortTheme.danger : Colors.white38,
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
              mainAxisSize: MainAxisSize.min,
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
