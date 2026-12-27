import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

/// `server/rules.js` repeats the game's timing so it can refuse impossible
/// records. This fails when the game changes and the server copy does not.
void main() {
  test('server rules match the game', () async {
    final ProcessResult result;
    try {
      result = await Process.run('node', [
        '--input-type=module',
        '-e',
        '''
import * as r from "./server/rules.js";
const levels = Array.from({ length: r.TOTAL_LEVELS }, (_, i) => i + 1);
console.log(JSON.stringify(levels.map((l) => [r.timeLimitSeconds(l), r.minClearSeconds(l)])));
''',
      ]);
    } on ProcessException {
      markTestSkipped('node is not installed');
      return;
    }
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final rows = jsonDecode(result.stdout as String) as List<dynamic>;
    expect(rows, hasLength(LevelConfig.totalLevels));

    final generator = LevelGenerator();
    final haul = CapsuleLoadFxTiming.celebrate + CraneTimeline.total;
    for (var level = 1; level <= rows.length; level++) {
      final [limit as int, minimum as int] = rows[level - 1] as List<dynamic>;
      expect(limit, generator.timerSecondsForLevel(level), reason: 'L$level');
      final fastest = haul * (generator.typeCountForLevel(level) - 1);
      expect(minimum, lessThan(fastest.inSeconds), reason: 'L$level');
      expect(minimum, greaterThan(fastest.inSeconds - 4), reason: 'L$level');
    }
  });
}
