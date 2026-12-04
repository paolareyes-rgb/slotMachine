/// Game-wide tuning values. Keep magic numbers here.
const Duration kTick = Duration(milliseconds: 100);
const int kAutosaveEveryTicks = 150; // 150 * 100ms = 15s
const int kSaveVersion = 1;
const double kStartingMoney = 10;
const double kBaseSpinCost = 2.0;
const double kBasePassiveIncomePerSec = 0.10;
const int kReelCount = 3;
const double kOfflineCapHours = 8;
const double kOfflineEfficiency = 0.5; // offline earns half as much
