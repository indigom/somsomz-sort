import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

/// Writes min-solve vs timer for levels 1–100 (seed 42).
void main() {
  test('pace report: min moves vs timer for levels 1–100', () async {
    final g = LevelGenerator(seed: 42);
    const solver = GroupSortSolver();
    final rows = <String>[];
    rows.add('level,types,min_moves,timer_s,sec_per_min_move,budget_ok');

    var worstRatio = 0.0;
    var worstLevel = 1;
    var minMovesSum = 0;
    var tightCount = 0;

    for (var level = 1; level <= LevelConfig.totalLevels; level++) {
      final state = g.generate(level);
      final minMoves = solver.minMoves(
        state.capsules,
        targetLoadCount: state.targetLoadCount,
        maxStates: level <= 40
            ? 120000
            : level <= 75
                ? 250000
                : 400000,
      );
      expect(minMoves, isNotNull, reason: 'level $level solvable');
      final moves = minMoves!;
      final timer = state.timerSecondsTotal;
      final secPer = timer / moves;
      // Rough play budget: allow ~2.5s per optimal move (FX + think).
      final budgetOk = secPer >= 2.5;
      if (!budgetOk) tightCount++;
      if (level == 1 || secPer < worstRatio) {
        worstRatio = secPer;
        worstLevel = level;
      }
      minMovesSum += moves;
      rows.add(
        '$level,${state.targetLoadCount},$moves,$timer,${secPer.toStringAsFixed(2)},$budgetOk',
      );
    }

    final outCandidates = [
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/internal',
      'build/pace',
    ];
    Directory? outDir;
    for (final path in outCandidates) {
      final dir = Directory(path);
      try {
        await dir.create(recursive: true);
        outDir = dir;
        break;
      } catch (_) {}
    }
    expect(outDir, isNotNull);
    final file = File('${outDir!.path}/whole-run-pace-report.csv');
    await file.writeAsString('${rows.join('\n')}\n');

    final summary = StringBuffer()
      ..writeln('---')
      ..writeln('cursor:')
      ..writeln('  subagentId: "bc-1a2df471-44e2-568a-9b54-cba7570a062a"')
      ..writeln('---')
      ..writeln()
      ..writeln('# Whole-run pace report (seed 42)')
      ..writeln()
      ..writeln('- Levels: 1–100 all BFS-solvable under whole-run rules')
      ..writeln('- Avg min moves: ${(minMovesSum / 100).toStringAsFixed(1)}')
      ..writeln(
        '- Tightest timer/min-move: L$worstLevel @ ${worstRatio.toStringAsFixed(2)}s/move',
      )
      ..writeln(
        '- Levels under 2.5s per optimal move: $tightCount / 100',
      )
      ..writeln('- CSV: `${file.path}`')
      ..writeln()
      ..writeln('## Sample bands')
      ..writeln()
      ..writeln('| Level | Min moves | Timer (s) | s/move |')
      ..writeln('|------:|----------:|----------:|-------:|');
    for (final level in [1, 10, 25, 50, 75, 100]) {
      final line = rows[level].split(',');
      summary.writeln(
        '| ${line[0]} | ${line[2]} | ${line[3]} | ${line[4]} |',
      );
    }

    final md = File('${outDir.path}/whole-run-pace-report.md');
    await md.writeAsString(summary.toString());

    // Soft assertion: at least early/mid bands should feel fair.
    expect(tightCount, lessThan(20));
  }, timeout: const Timeout(Duration(minutes: 8)));
}
