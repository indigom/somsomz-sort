import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled audio files exist', () {
    for (final path in [
      Sfx.bgmAsset,
      Sfx.choiceAsset,
      Sfx.collectFailAsset,
      Sfx.collectSuccessAsset,
      Sfx.collectAttachAsset,
      Sfx.craneMovementAsset,
      Sfx.missionFailedAsset,
      Sfx.missionSuccessAsset,
    ]) {
      expect(File('assets/$path').existsSync(), isTrue, reason: path);
    }
  });

  test('cues follow select, reject, complete, and crane haul', () async {
    SharedPreferences.setMockInitialValues({});
    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();

    await controller.noteUserGesture();
    await controller.noteUserGesture();
    expect(sfx.played.where((cue) => cue == 'bgm'), hasLength(1));

    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(characters: [CharacterType.aqua]),
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.lime,
            ],
          ),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: false,
      ),
    );

    controller.tapCapsule(2);
    expect(sfx.played, contains('choice'));

    controller.tapCapsule(0);
    expect(sfx.played, contains('collect-fail'));

    controller.tapCapsule(2);
    controller.tapCapsule(1);
    controller.tapCapsule(0);
    // Success cue fires when the pour seals the tube, before the jump ends.
    expect(sfx.played, contains('collect-success'));
    expect(sfx.played, isNot(contains('collect-attach')));
    expect(controller.state!.capsules[0].isComplete, isTrue);

    controller.completeCharacterJump();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);

    await Future<void>.delayed(CapsuleLoadFxTiming.celebrate);
    expect(sfx.played, contains('crane-movement'));
  });

  test('muted sound records no cues', () async {
    SharedPreferences.setMockInitialValues({});
    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();
    await controller.setSoundEnabled(false);
    await controller.noteUserGesture();
    expect(controller.soundEnabled, isFalse);
    expect(sfx.played, isEmpty);
  });
}
