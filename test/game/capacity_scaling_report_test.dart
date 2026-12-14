import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

/// Rewrites capacity-scaling-report.md (capacity + timer + mix scramble).
void main() {
  test('write capacity-scaling-report.md', () async {
    final g = LevelGenerator(seed: 42);
    const solver = GroupSortSolver();
    const levels = [1, 10, 25, 30, 50, 60, 75, 100];
    const mixLevels = [1, 10, 25, 50, 75, 100];

    // Before (PR #12 reverse-scramble, seed 42) — measured on
    // cursor/tighter-timer-empties-062a.
    const beforeRows = <(int, int, double, int, int, int)>[
      // level, maxRun, avgTypes, adjSamePct, minMoves, genMs
      (1, 3, 1.50, 75, 3, 256),
      (10, 3, 1.50, 75, 3, 215),
      (25, 4, 1.60, 80, 4, 280),
      (50, 5, 1.71, 83, 6, 434),
      (75, 6, 1.56, 88, 7, 610),
      (100, 6, 1.60, 87, 8, 687),
    ];

    final buf = StringBuffer()
      ..writeln('---')
      ..writeln('cursor:')
      ..writeln('  subagentId: "bc-1a2df471-44e2-568a-9b54-cba7570a062a"')
      ..writeln('---')
      ..writeln()
      ..writeln('# Capacity scaling report')
      ..writeln()
      ..writeln('## Capacity bands')
      ..writeln()
      ..writeln('| Levels | Capacity |')
      ..writeln('|--------|----------|')
      ..writeln('| 1–24 | 4 |')
      ..writeln('| 25–49 | 5 |')
      ..writeln('| 50–74 | 6 |')
      ..writeln('| 75–100 | 7 |')
      ..writeln()
      ..writeln(
        'Single API: `capsuleCapacityForLevel` in `lib/game/level_config.dart`.',
      )
      ..writeln()
      ..writeln('## Empty helpers (tightened)')
      ..writeln()
      ..writeln('| Type band (levels) | Old empties | New empties |')
      ..writeln('|--------------------|------------:|------------:|')
      ..writeln('| 3 types (L1–10) | 2 | 1 |')
      ..writeln('| 4 types (L11–25) | 2 | 1 |')
      ..writeln('| 5 types (L26–40) | 2 | 1 |')
      ..writeln('| 6 types (L41–55) | 2 | 1 |')
      ..writeln('| 7 types (L56–75) | 3 | 2 |')
      ..writeln('| 8 types (L76–100) | 3 | 2 |')
      ..writeln()
      ..writeln('## Timer (72% curve pack-scaled ×2.25 so L1 = 90s)')
      ..writeln()
      ..writeln(
        'Prior full budget ≈ L1 56s / L100 354s. PR #12/#13 used '
        '`max(30, round(full × 0.6))` → L1 ≈ 34s / L100 ≈ 212s. '
        'Then `max(36, round(full × 0.72))` → base L1 40s / L100 255s. '
        'This stack enlarges that whole curve ×2.25 (90/40), floor 81s — '
        'one curve, no L1-only override: L1 90 / L2 92 / … / L100 574.',
      )
      ..writeln()
      ..writeln('## Capsule art')
      ..writeln()
      ..writeln(
        'Vertical 3-slice stretch (`CapsuleTubeArt`) for raster tubes; '
        'placeholder glass uses capacity-aware slots.',
      )
      ..writeln()
      ..writeln('## Solver gate')
      ..writeln()
      ..writeln(
        'BFS `maxStates` scales with types + capacity (×1.5 / ×2 / ×2.8 for '
        'cap 5 / 6 / 7). Levels 1–100 solvable under whole-run rules (seed 42).',
      )
      ..writeln()
      ..writeln('## Sample levels after tighter timer + empties (seed 42)')
      ..writeln()
      ..writeln(
        '| Level | Types | Capacity | Empties | Min moves | Timer (s) | Sec / min-move |',
      )
      ..writeln(
        '|------:|------:|---------:|--------:|----------:|----------:|---------------:|',
      );

    final genSw = Stopwatch()..start();
    final afterMix = <int, ({BoardMixMetrics mix, int moves, int genMs, int timer})>{};
    for (final level in levels) {
      final sw = Stopwatch()..start();
      final state = g.generate(level);
      sw.stop();
      final minMoves = solver.minMoves(
        state.capsules,
        targetLoadCount: state.targetLoadCount,
        maxStates: g.solverMaxStatesForTest(level),
      );
      expect(minMoves, isNotNull, reason: 'L$level solvable');
      final moves = minMoves!;
      final timer = state.timerSecondsTotal;
      final empties = g.emptyCapsuleCountForLevel(level);
      buf.writeln(
        '| $level | ${state.targetLoadCount} | '
        '${capsuleCapacityForLevel(level)} | $empties | $moves | $timer | '
        '${(timer / moves).toStringAsFixed(2)} |',
      );
      if (mixLevels.contains(level)) {
        afterMix[level] = (
          mix: evaluateBoardMix(state.capsules),
          moves: moves,
          genMs: sw.elapsedMilliseconds,
          timer: timer,
        );
      }
    }
    genSw.stop();

    buf
      ..writeln()
      ..writeln(
        'Sample generate+solve wall time for 8 levels: '
        '${genSw.elapsedMilliseconds}ms.',
      )
      ..writeln()
      ..writeln('## Start-board scramble mix (stacked on PR #12)')
      ..writeln()
      ..writeln(
        'Gates (`BoardMixMetrics.isWellMixed`): max contiguous same-type run '
        '≤2 (≤3 when capacity ≥ 6); avg distinct types / filled tube ≥ 1.50 '
        '(≥1.40 when capacity ≥ 6); adjacent same-type pair ratio ≤ 0.55 '
        '(≤0.65 when capacity ≥ 6). Generator prefers constructive stripe / '
        'pair-stripe deals proven by BFS; reverse-scramble is fallback only.',
      )
      ..writeln()
      ..writeln('### Before vs after (seed 42)')
      ..writeln()
      ..writeln(
        '| Level | Before maxRun | After maxRun | Before avgTypes | After avgTypes | '
        'Before adjSame | After adjSame | Before minMoves | After minMoves | '
        'Before gen (ms) | After gen (ms) | Timer (s) | Sec / after-min-move |',
      )
      ..writeln(
        '|------:|-------------:|------------:|----------------:|---------------:|'
        '---------------:|-------------:|----------------:|---------------:|'
        '---------------:|-------------:|----------:|---------------------:|',
      );

    for (final row in beforeRows) {
      final level = row.$1;
      final after = afterMix[level]!;
      final adjAfter = (after.mix.adjacentSameRatio * 100).round();
      buf.writeln(
        '| $level | ${row.$2} | ${after.mix.maxRunLength} | '
        '${row.$3.toStringAsFixed(2)} | ${after.mix.avgDistinctTypes.toStringAsFixed(2)} | '
        '${row.$4}% | $adjAfter% | ${row.$5} | ${after.moves} | '
        '${row.$6} | ${after.genMs} | ${after.timer} | '
        '${(after.timer / after.moves).toStringAsFixed(2)} |',
      );
      expect(after.mix.isWellMixed(capacity: capsuleCapacityForLevel(level)), isTrue);
    }

    buf
      ..writeln()
      ..writeln(
        'Min-moves rose sharply (e.g. L1 3→10, L50 6→31). Timer is the 72% '
        'curve pack-scaled ×2.25 (L1 90s, floor 81s) so samples stay well '
        'above 4s per optimal move.',
      )
      ..writeln()
      ..writeln('## Flicker fix (complete → crane haul)')
      ..writeln()
      ..writeln(
        'Two gaps: (1) `beginLoadFxHaul` no longer commits load — only '
        '`markLoadFxGrabbed` does. (2) `grabHideProgress` aligns with claw '
        '`showCargo` (55% of closeClaw) so board hide and cargo share a frame.',
      )
      ..writeln()
      ..writeln('## Debug level entry')
      ..writeln()
      ..writeln(
        '- Debug builds (`kDebugMode`): level select unlocks all 100 levels.',
      )
      ..writeln(
        '- Release: `--dart-define=UNLOCK_ALL_LEVELS=true` (default off).',
      )
      ..writeln();

    const candidates = [
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/internal',
      'build/capacity',
    ];
    Directory? outDir;
    for (final path in candidates) {
      final dir = Directory(path);
      try {
        await dir.create(recursive: true);
        outDir = dir;
        break;
      } catch (_) {}
    }
    expect(outDir, isNotNull);
    final file = File('${outDir!.path}/capacity-scaling-report.md');
    await file.writeAsString(buf.toString());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
