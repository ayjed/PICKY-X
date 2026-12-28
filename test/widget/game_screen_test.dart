import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:picky_x/core/constants/app_strings.dart';
import 'package:picky_x/features/game/controllers/game_controller.dart';
import 'package:picky_x/features/game/game_screen.dart';
import 'package:picky_x/features/game/widgets/game_stats.dart';
import 'package:picky_x/features/game/widgets/memory_card.dart';
import 'package:picky_x/services/local_preferences_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalPreferencesService prefsService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefsService = await LocalPreferencesService.init();
  });

  Widget createTestableGameScreen() {
    return MaterialApp(
      home: GameScreen(prefsService: prefsService),
    );
  }

  group('GameScreen Widget Tests', () {
    testWidgets('Renders top HUD stats and 16 memory cards', (tester) async {
      await tester.pumpWidget(createTestableGameScreen());

      expect(find.byType(GameStats), findsOneWidget);
      expect(find.text(AppStrings.moves), findsOneWidget);
      expect(find.text(AppStrings.pairs), findsOneWidget);
      expect(find.text('0/8'), findsOneWidget);

      // Verify all 16 memory card widgets exist
      expect(find.byType(MemoryCard), findsNWidgets(16));
    });

    testWidgets('Tapping first card initiates flip', (tester) async {
      await tester.pumpWidget(createTestableGameScreen());

      final firstCardFinder = find.byType(MemoryCard).first;
      await tester.tap(firstCardFinder);
      await tester.pumpAndSettle();

      // Semantics should indicate revealed
      expect(find.bySemanticsLabel(RegExp(r'Revealed')), findsOneWidget);
    });

    testWidgets('Restart button resets HUD stats and regenerates board',
        (tester) async {
      await tester.pumpWidget(createTestableGameScreen());

      // Tap card 0 and card 1
      await tester.tap(find.byType(MemoryCard).at(0));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(MemoryCard).at(1));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('1'), findsOneWidget); // 1 move

      // Tap restart
      final restartBtn = find.byTooltip(AppStrings.restart);
      expect(restartBtn, findsOneWidget);
      await tester.tap(restartBtn);
      await tester.pumpAndSettle();

      // Metrics should be reset to 0
      expect(find.text('0/8'), findsOneWidget);
    });

    GameController controller(WidgetTester tester) => tester
        .widgetList<ListenableBuilder>(find.byType(ListenableBuilder))
        .map((builder) => builder.listenable)
        .whereType<GameController>()
        .single;

    testWidgets(
        'rapid restarts discard the mismatch and restart the HUD clock once',
        (tester) async {
      await tester.pumpWidget(createTestableGameScreen());
      final game = controller(tester);
      final cards = find.byType(MemoryCard);
      final restart = find.byTooltip(AppStrings.restart);
      for (var i = 0; i < 4; i++) {
        final other = game.deck.indexWhere(
          (card) => card.pairKey != game.deck.first.pairKey,
        );
        await tester.tap(cards.first);
        await tester.tap(cards.at(other));
        await tester.pump();
        expect(game.hasPendingMismatchTimer, isTrue);
        await tester.tap(restart);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(cards.first);
      await tester.pump(const Duration(milliseconds: 999));
      GameStats stats() => tester.widget<GameStats>(find.byType(GameStats));
      expect(stats().elapsedSeconds, 0);
      expect(stats().moves, 0);
      expect(game.deck.first.isFaceUp, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      expect(stats().elapsedSeconds, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('restarting during win feedback cannot replace the new board',
        (tester) async {
      final pulses = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') pulses.add(call.arguments);
        return null;
      });
      addTearDown(() =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(createTestableGameScreen());
      final game = controller(tester);
      for (var i = 0; i < game.totalPairs; i++) {
        game.applyWandBooster();
      }
      await tester.pump();
      expect(game.state.isCompleted, isTrue);
      expect(pulses.last, 'HapticFeedbackType.heavyImpact');
      pulses.clear();
      await tester.tap(find.byTooltip(AppStrings.restart));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(pulses, isEmpty);
      expect(prefsService.bestMoves, isNull);
      expect(find.byType(GameScreen), findsOneWidget);
      expect(game.matchedPairs, 0);
      expect(game.elapsedSeconds, 0);
    });

    testWidgets('a completed game still records the winning board once',
        (tester) async {
      await tester.pumpWidget(createTestableGameScreen());
      final game = controller(tester);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
          SystemChannels.platform, (_) async => null);
      addTearDown(() =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      for (var i = 0; i < game.deck.length; i++) {
        if (game.deck[i].isMatched) continue;
        game.handleCardTap(i);
        final other = game.deck.indexWhere(
          (card) =>
              card.id != game.deck[i].id &&
              card.pairKey == game.deck[i].pairKey,
        );
        game.handleCardTap(other);
      }
      expect(game.state.isCompleted, isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(prefsService.bestMoves, game.totalPairs);
      expect(find.byType(GameScreen), findsNothing);
    });

    for (final peek in [true, false]) {
      testWidgets(
          'leaving cancels ${peek ? "peek" : "mismatch"} before the exit animation',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          home: const Scaffold(body: Text('Menu')),
          routes: {'/game': (_) => GameScreen(prefsService: prefsService)},
        ));
        final route =
            Navigator.of(tester.element(find.text('Menu'))).pushNamed('/game');
        await tester.pumpAndSettle();
        final game = controller(tester);
        game.handleCardTap(0);
        if (peek) {
          game.applyPeekBooster();
        } else {
          game.handleCardTap(game.deck.indexWhere(
            (card) => card.pairKey != game.deck.first.pairKey,
          ));
        }
        await tester.pump();
        expect(
            game.hasPendingMismatchTimer || game.hasPendingPeekTimer, isTrue);
        final beforeExit = game.state;
        if (peek) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byTooltip('Back'));
        }
        await tester.pump();
        expect(game.hasPendingMismatchTimer, isFalse);
        expect(game.hasPendingPeekTimer, isFalse);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await route;
        expect(game.isDisposed, isTrue);
        expect(game.state, same(beforeExit));
        expect(find.text('Menu'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
