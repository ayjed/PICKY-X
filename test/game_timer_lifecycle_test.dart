import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:picky_x/features/campaign/models/level_model.dart';
import 'package:picky_x/features/game/controllers/game_controller.dart';
import 'package:picky_x/features/game/models/game_state.dart';

const rush = LevelModel(
  id: 1,
  worldNumber: 1,
  worldName: 'Test',
  gridRows: 2,
  gridCols: 2,
  maxMoves: 1,
  star3MinMovesRemaining: 1,
  star2MinMovesRemaining: 0,
  timeLimitSeconds: 1,
);

int differentCard(GameController game) =>
    game.deck.indexWhere((card) => card.pairKey != game.deck.first.pairKey);

void main() {
  testWidgets('rapid restarts leave exactly one clock starting on the next tap',
      (tester) async {
    final game = GameController(random: Random(1));
    for (var i = 0; i < 12; i++) {
      game.handleCardTap(0);
      if (i.isEven) {
        game.handleCardTap(differentCard(game));
      } else {
        game.applyPeekBooster();
      }
      await tester.pump(const Duration(milliseconds: 95));
      game.resetGame();
      expect(game.hasPendingMismatchTimer, isFalse);
      expect(game.hasPendingPeekTimer, isFalse);
    }
    final untouched = game.state;
    await tester.pump(const Duration(seconds: 4));
    expect(game.state, same(untouched));
    game.handleCardTap(0);
    await tester.pump(const Duration(milliseconds: 999));
    expect(game.elapsedSeconds, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(game.elapsedSeconds, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(game.elapsedSeconds, 4);
    game.dispose();
  });

  testWidgets('restart in a flip hook cannot insert an old card',
      (tester) async {
    final game = GameController(random: Random(2));
    game.onFlip = game.resetGame;
    game.handleCardTap(0);
    expect(game.state.firstSelectedIndex, isNull);
    expect(game.deck.any((card) => card.isFaceUp), isFalse);
    game.dispose();
  });

  testWidgets('a listener can reset at timer start or second selection',
      (tester) async {
    for (final atStart in [true, false]) {
      final game = GameController(random: Random(3));
      game.addListener(() {
        if (game.status == GameStatus.playing &&
            (atStart || game.state.secondSelectedIndex != null)) {
          game.resetGame();
        }
      });
      game.handleCardTap(0);
      if (!atStart) game.handleCardTap(differentCard(game));
      expect(game.status, GameStatus.idle);
      expect(game.state.firstSelectedIndex, isNull);
      expect(game.isInputLocked, isFalse);
      expect(game.hasPendingMismatchTimer, isFalse);
      game.dispose();
    }
  });

  testWidgets('restart from a peek listener never unlocks the next mismatch',
      (tester) async {
    final game = GameController(random: Random(4), mismatchDelayMs: 3000);
    game.addListener(() {
      if (game.state.isPeekActive) game.resetGame();
    });
    game.applyPeekBooster();
    expect(game.hasPendingPeekTimer, isFalse);
    game.handleCardTap(0);
    game.handleCardTap(differentCard(game));
    await tester.pump(const Duration(milliseconds: 2500));
    expect(game.isInputLocked, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.isInputLocked, isFalse);
    game.dispose();
  });

  for (final peek in [false, true]) {
    testWidgets(
        'timeout wins over a pending ${peek ? "peek" : "last mismatch"}',
        (tester) async {
      var timeouts = 0;
      var outOfMoves = 0;
      final game = GameController(
        random: Random(5),
        level: rush,
        onTimeUp: () => timeouts++,
        onOutOfMoves: () => outOfMoves++,
      );
      game.handleCardTap(0);
      await tester.pump(const Duration(milliseconds: 900));
      if (peek) {
        game.applyPeekBooster();
      } else {
        game.handleCardTap(differentCard(game));
      }
      await tester.pump(const Duration(milliseconds: 100));
      final failed = game.state;
      await tester.pump(const Duration(seconds: 4));
      expect(game.state, same(failed));
      expect(game.status, GameStatus.failed);
      expect(game.isInputLocked, isTrue);
      expect(game.state.isPeekActive, isFalse);
      expect(game.deck.any((card) => card.isPeekRevealed), isFalse);
      expect(timeouts, 1);
      expect(outOfMoves, 0);
      game.dispose();
    });
  }

  testWidgets('a timeout listener can restart without a stale failure event',
      (tester) async {
    var calls = 0;
    final game = GameController(level: rush, onTimeUp: () => calls++);
    game.addListener(() {
      if (game.status == GameStatus.failed) game.resetGame();
    });
    game.handleCardTap(0);
    await tester.pump(const Duration(seconds: 2));
    expect(game.status, GameStatus.idle);
    expect(calls, 0);
    game.dispose();
  });
}
