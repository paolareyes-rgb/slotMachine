import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/symbol_definitions.dart';
import '../data/upgrade_definitions.dart';
import '../logic/slot_engine.dart';
import '../logic/upgrade_manager.dart';
import '../models/game_state.dart';
import '../services/save_service.dart';
import '../ui/screens/slotdatabase.dart';
// Overridden in main.dart
final saveServiceProvider =
    Provider<SaveService>((ref) => throw UnimplementedError());
final initialStateProvider = Provider<GameState>((ref) => GameState.initial());
final offlineEarningsProvider = Provider<double>((ref) => 0);

final slotEngineProvider = Provider((ref) => SlotEngine(kSymbols));
final upgradeManagerProvider =
    Provider((ref) => const UpgradeManager(kUpgrades));
final lastSpinProvider = StateProvider<SpinResult?>((ref) => null);
final secondSpinProvider = StateProvider<SpinResult?>((ref) => null);

final gameProvider =
    NotifierProvider<GameNotifier, GameState>(GameNotifier.new);

final currentPlayerIdProvider = StateProvider<int?>((ref) => null);

/// Manages Day (Light) and Night (Dark) mode toggle.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);


class GameNotifier extends Notifier<GameState> {
  Timer? _timer;
  double _spinAccumulator = 0;
  int _ticks = 0;

  @override
  GameState build() {
    _timer = Timer.periodic(kTick, (_) => _tick());
    ref.onDispose(() => _timer?.cancel());
    return ref.read(initialStateProvider);
  }

  UpgradeManager get _manager => ref.read(upgradeManagerProvider);

  /// Called by the lever.
  void pullLever() {
    if (state.money < kBaseSpinCost) return;
    HapticFeedback.mediumImpact();
    _spin();
  }

  Future<void> _spin() async {
    if (state.money < kBaseSpinCost) return;

    final engine = ref.read(slotEngineProvider);
    final luck = _manager.luck(state);
    final multiplier = _manager.payoutMultiplier(state);
    final hasDual = _manager.hasSecondSlot(state);

    // Spin Machine 1
    final result1 = engine.spin(luck: luck);
    final payout1 = result1.basePayout * multiplier;
    ref.read(lastSpinProvider.notifier).state = result1;

    var totalCost = kBaseSpinCost;
    var totalPayout = payout1;
    var spinsCount = 1;

    SpinResult? result2;

    // Spin Machine 2 if unlocked and affordable
    if (hasDual && (state.money - kBaseSpinCost) >= kBaseSpinCost) {
      result2 = engine.spin(luck: luck);
      final payout2 = result2.basePayout * multiplier;
      ref.read(secondSpinProvider.notifier).state = result2;
      totalCost += kBaseSpinCost;
      totalPayout += payout2;
      spinsCount += 1;
    }

    state = state.copyWith(
      money: state.money - totalCost + totalPayout,
      totalSpins: state.totalSpins + spinsCount,
    );

    // Save the player's updated score in SQLite.
    final playerId = ref.read(currentPlayerIdProvider);

    if (playerId != null) {
      await SlotDatabase.instance.recordSpin(
        playerId: playerId,
        item1: result1.reels[0].id,
        item2: result1.reels[1].id,
        item3: result1.reels[2].id,
        pointsEarned: payout1,
      );
      if (result2 != null) {
        await SlotDatabase.instance.recordSpin(
          playerId: playerId,
          item1: result2.reels[0].id,
          item2: result2.reels[1].id,
          item3: result2.reels[2].id,
          pointsEarned: result2.basePayout * multiplier,
        );
      }
      await SlotDatabase.instance.updatePlayerScore(
        playerId,
        state.money,
      );
    }
  }

  bool buyUpgrade(String id) {
    final next = _manager.purchase(id, state);
    if (next == null) return false;
    state = next;
    return true;
  }

  /// The one and only game loop: passive income + idle spins + autosave.
  void _tick() {
    final dt = kTick.inMilliseconds / 1000.0;
    final passive = _manager.passiveIncomePerSecond(state) * dt;

    // Apply passive income
    state = state.copyWith(money: state.money + passive);

    // Process auto-spins only if the player can afford them
    final perSecond = _manager.autoSpinsPerSecond(state);
    _spinAccumulator += perSecond * dt;
    while (_spinAccumulator >= 1) {
      if (state.money < kBaseSpinCost) break;
      _spinAccumulator -= 1;
      _spin();
    }
    if (++_ticks % kAutosaveEveryTicks == 0) saveNow();
  }

  Future<void> saveNow() {
    state = state.copyWith(lastSaved: DateTime.now());
    return ref.read(saveServiceProvider).save(state);
  }
}
