import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../../game/level_config.dart';
import '../theme.dart';
import 'game_screen.dart';

class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({super.key});

  static const int totalLevels = LevelConfig.totalLevels;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<GameController>();
    final unlocked = controller.maxUnlockedLevel;

    return Scaffold(
      appBar: AppBar(
        title: const Text('레벨 선택'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [MagicSortTheme.spaceNavy, MagicSortTheme.deepSpace],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                '해금 $unlocked / $totalLevels',
                style: TextStyle(
                  color: MagicSortTheme.starlight.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.92,
                ),
                itemCount: totalLevels,
                itemBuilder: (context, index) {
                  final level = index + 1;
                  final open = level <= unlocked;
                  final types = controller.generator.typeCountForLevel(level);
                  return Material(
                    color: open
                        ? MagicSortTheme.nebula.withValues(alpha: 0.85)
                        : Colors.white10,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: !open
                          ? null
                          : () {
                              controller.startLevel(level);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const GameScreen(),
                                ),
                              );
                            },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            open ? Icons.rocket_launch : Icons.lock,
                            color: open
                                ? MagicSortTheme.accent
                                : Colors.white24,
                            size: 18,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$level',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: open
                                  ? MagicSortTheme.starlight
                                  : Colors.white30,
                            ),
                          ),
                          Text(
                            open ? '유형 $types' : '',
                            style: TextStyle(
                              fontSize: 9,
                              color: MagicSortTheme.starlight
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
