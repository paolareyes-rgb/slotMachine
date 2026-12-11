import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/number_formatter.dart';
import '../../providers/game_provider.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/slot_machine.dart';
import 'shop_screen.dart';
import 'slotdatabase.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  final _confettiController = ConfettiController();

  @override
  void initState() {
    super.initState();
    // Welcome-back message for offline earnings.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final earned = ref.read(offlineEarningsProvider);
      if (earned > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Welcome back! You earned \$${formatNumber(earned)} while away.'),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameProvider);
    final manager = ref.watch(upgradeManagerProvider);
    final perSec = manager.autoSpinsPerSecond(state);
    final passiveIncome = manager.passiveIncomePerSecond(state);
    final hasDual = manager.hasSecondSlot(state);
    final canAffordSpin = state.money >= kBaseSpinCost;

    // Trigger confetti every time 3 matching symbols (jackpot) occur
    ref.listen(lastSpinProvider, (previous, next) {
      if (next != null && next.isJackpot) {
        _confettiController.play();
      }
    });
    ref.listen(secondSpinProvider, (previous, next) {
      if (next != null && next.isJackpot) {
        _confettiController.play();
      }
    });

    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    return ConfettiOverlay(
      controller: _confettiController,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Slot Clicker'),
          actions: [
            IconButton(
              icon: Icon(isDark ? Icons.wb_sunny : Icons.nights_stay),
              tooltip: isDark ? 'Switch to Day Mode' : 'Switch to Night Mode',
              onPressed: () {
                ref.read(themeModeProvider.notifier).state =
                    isDark ? ThemeMode.light : ThemeMode.dark;
              },
            ),
            IconButton(
              icon: const Icon(Icons.shopping_cart),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShopScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.leaderboard),
              tooltip: 'Leaderboard',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LeaderboardPopup(),
                ),
              ),
            ),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('\$${formatNumber(state.money)}',
                    style: Theme.of(context).textTheme.displayMedium),
                Text('+\$${passiveIncome.toStringAsFixed(2)}/s'
                    '  •  x${manager.payoutMultiplier(state).toStringAsFixed(2)} payout'
                    '  •  ${perSec.toStringAsFixed(1)} auto pulls/s'),
                const SizedBox(height: 24),
                const SlotMachine(),
                if (hasDual) ...[
                  const SizedBox(height: 16),
                  const Text('Slot Machine #2',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber)),
                  const SizedBox(height: 8),
                  SlotMachine(spinProvider: secondSpinProvider),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 40, vertical: 20)),
                  onPressed: canAffordSpin
                      ? () => ref.read(gameProvider.notifier).pullLever()
                      : null,
                  icon: const Icon(Icons.casino),
                  label: Text(
                    hasDual
                        ? 'PULL DUAL (\$${(kBaseSpinCost * 2).toStringAsFixed(2)})'
                        : 'PULL (\$${kBaseSpinCost.toStringAsFixed(2)})',
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LeaderboardPopup extends StatelessWidget {
  const LeaderboardPopup({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🏆 Leaderboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: LeaderboardDatabase.instance.getLeaderboard(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final players = snapshot.data!;

          if (players.isEmpty) {
            return const Center(child: Text('No scores recorded yet!'));
          }

          return ListView.builder(
            itemCount: players.length,
            itemBuilder: (context, index) {
              final player = players[index];

              return ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(player['player_name']?.toString() ?? 'Player'),
                trailing: Text('${player['score']} pts'),
              );
            },
          );
        },
      ),
    );
  }
}
