import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

/// Rewrites capacity-scaling-report.md with tighter timer + empties measurements.
void main() {
  test('write capacity-scaling-report.md', () async {
    final g = LevelGenerator(seed: 42);
    const solver = GroupSortSolver();
    const levels = [1, 10, 25, 30, 50, 60, 75, 100];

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
      ..writeln('## Timer (~60% of prior full curve)')
      ..writeln()
      ..writeln(
        'Prior full budget ≈ L1 56s / L100 354s. New: '
        '`max(30, round(full × 0.6))` → L1 ≈ 34s / L100 ≈ 212s.',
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
    for (final level in levels) {
      final state = g.generate(level);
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
    }
    genSw.stop();

    buf
      ..writeln()
      ..writeln(
        'Sample generate+solve wall time for 8 levels: '
        '${genSw.elapsedMilliseconds}ms.',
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
