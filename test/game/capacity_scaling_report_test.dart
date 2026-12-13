import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

/// Writes capacity scaling measurements for the agent report.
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
        'Single API: `capsuleCapacityForLevel` in `lib/game/level_config.dart` '
        '(also `LevelGenerator.capacityForLevel`).',
      )
      ..writeln()
      ..writeln('## Capsule art')
      ..writeln()
      ..writeln(
        'Raster tubes use a **vertical 3-slice stretch** (`CapsuleTubeArt`): '
        'top/bottom chrome sized from tube width; middle band stretches for '
        'taller capacities (5–7). Placeholder glass still uses decoration + '
        'capacity-aware character slots.',
      )
      ..writeln()
      ..writeln('## Solver gate')
      ..writeln()
      ..writeln(
        'Generation BFS `maxStates` scales with type count and capacity '
        '(×1.5 / ×2.0 / ×2.8 for cap 5 / 6 / 7). Levels 1–100 remain '
        'BFS-solvable under whole-run rules (seed 42).',
      )
      ..writeln()
      ..writeln('## Timer')
      ..writeln()
      ..writeln(
        'Timer formula unchanged (not capacity-adjusted). Table measures '
        'min-moves vs existing timer after capacity increase.',
      )
      ..writeln()
      ..writeln('## Sample levels (seed 42)')
      ..writeln()
      ..writeln(
        '| Level | Types | Capacity | Min moves | Timer (s) | Sec / min-move |',
      )
      ..writeln(
        '|------:|------:|---------:|----------:|----------:|---------------:|',
      );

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
      final secPer = timer / moves;
      buf.writeln(
        '| $level | ${state.targetLoadCount} | '
        '${capsuleCapacityForLevel(level)} | $moves | $timer | '
        '${secPer.toStringAsFixed(2)} |',
      );
    }

    buf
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
