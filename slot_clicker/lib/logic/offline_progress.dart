import 'dart:math';

import '../core/constants.dart';
import '../models/game_state.dart';
import 'slot_engine.dart';
import 'upgrade_manager.dart';

class OfflineResult {
  final double earned;
  final Duration away;
  const OfflineResult(this.earned, this.away);
}

class OfflineProgress {
  static OfflineResult calculate({
    required GameState state,
    required DateTime now,
    required SlotEngine engine,
    required UpgradeManager manager,
  }) {
    final away = now.difference(state.lastSaved);
    if (away.isNegative) return const OfflineResult(0, Duration.zero);

    final seconds = min(away.inSeconds.toDouble(), kOfflineCapHours * 3600);
    final passiveEarned =
        seconds * manager.passiveIncomePerSecond(state) * kOfflineEfficiency;

    final spins = manager.autoSpinsPerSecond(state) * seconds;
    final netExpectedPerSpin =
        (engine.expectedPayout() * manager.payoutMultiplier(state)) -
            kBaseSpinCost;
    final spinEarned = spins > 0 && netExpectedPerSpin > 0
        ? spins * netExpectedPerSpin * kOfflineEfficiency
        : 0.0;

    final earned = passiveEarned + spinEarned;
    return OfflineResult(earned, away);
  }
}
