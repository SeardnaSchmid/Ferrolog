import 'dart:math';

import 'language.dart';
import 'units.dart';

/// Plates per side for a barbell. The calculator works in the shown unit.

/// Bars to choose from, the first is the default: a men's, a women's and a technique bar.
const barChoices = {WeightUnit.kg: [20.0, 15.0, 10.0], WeightUnit.lb: [45.0, 35.0, 15.0]};

/// Plates a gym usually has; all of them are available until some are switched off.
const plateChoices = {
  WeightUnit.kg: [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25, 0.5],
  WeightUnit.lb: [45.0, 35.0, 25.0, 10.0, 5.0, 2.5],
};

class BarbellSetup {
  final double bar;

  /// The plates there are; empty = the usual ones ([plateChoices]). Only a choice made on purpose says something
  /// about the smallest step (see Store.loadStepOf), so picking just another bar never changes the progression.
  final List<double> plates;

  BarbellSetup(this.bar, Iterable<double> plates)
      : plates = List.unmodifiable(plates.where((p) => p.isFinite && p > 0).toSet());

  /// [plates] as picked: all the usual ones are stored as no choice.
  factory BarbellSetup.of(double bar, Iterable<double> plates, WeightUnit unit) {
    final picked = plates.toSet(), usual = plateChoices[unit]!;
    return BarbellSetup(bar, picked.length == usual.length && picked.containsAll(usual) ? const [] : picked);
  }

  /// Nothing picked: the usual bar and plates.
  bool isDefault(WeightUnit unit) => plates.isEmpty && bar == barChoices[unit]!.first;

  factory BarbellSetup.defaults(WeightUnit unit) => BarbellSetup(barChoices[unit]!.first, const []);

  Map<String, dynamic> toJson() => {'bar': bar, 'plates': plates};

  factory BarbellSetup.fromJson(Map<String, dynamic> j) {
    final bar = (j['bar'] as num).toDouble();
    if (!bar.isFinite || bar <= 0) throw const FormatException('Invalid bar weight');
    return BarbellSetup(bar, (j['plates'] as List).map((p) => (p as num).toDouble()));
  }
}

Map<WeightUnit, BarbellSetup> barbellSetupsFromJson(Map<String, dynamic>? j) => {
      for (final u in WeightUnit.values)
        if (j?[u.name] case final Map<String, dynamic> setup) u: BarbellSetup.fromJson(setup),
    };

Map<String, dynamic> barbellSetupsToJson(Map<WeightUnit, BarbellSetup> setups) =>
    setups.map((u, setup) => MapEntry(u.name, setup.toJson()));

/// The plates on each side for [total] on a bar of [bar], heaviest first, as many of each as needed;
/// empty for the bare bar. Null when [plates] can't make it (below the bar, or a remainder left).
List<double>? platesPerSide(double total, {double bar = 20, required List<double> plates}) {
  final sizes = [...plates.where((p) => p.isFinite && p > 1e-6)]..sort((a, b) => b.compareTo(a));
  final failed = <(int, int)>{};
  List<double>? load(int i, double left) {
    if (left.abs() < 1e-6) return [];
    if (left < 0 || i == sizes.length) return null;
    if (!failed.add((i, (left * 1e6).round()))) return null;
    final p = sizes[i];
    for (var count = ((left + 1e-6) / p).floor(); count >= 0; count--) {
      if (load(i + 1, left - count * p) case final rest?) {
        return [...List.filled(count, p), ...rest];
      }
    }
    return null;
  }
  return load(0, (total - bar) / 2);
}

/// Every total [setup] can load up to [upTo], in the shown unit, lightest (the bare bar) first.
List<double> loadableTotals(BarbellSetup setup, double upTo) {
  final plates = setup.plates.isEmpty ? plateChoices[unit.value]! : setup.plates;
  int fine(double v) => (v * 1000).round();
  final sizes = {for (final p in plates) if (fine(p) > 0) fine(p)};
  final side = fine((upTo - setup.bar) / 2);
  if (side < 0 || sizes.isEmpty) return const [];
  final grid = sizes.reduce((a, b) => a.gcd(b));
  final fits = List.filled(side ~/ grid + 1, false)..[0] = true;
  for (var i = 1; i < fits.length; i++) {
    fits[i] = sizes.any((p) => p ~/ grid <= i && fits[i - p ~/ grid]);
  }
  return [for (final (i, ok) in fits.indexed) if (ok) setup.bar + 2 * i * grid / 1000];
}

/// Whether [setup] can load [kg].
bool isLoadable(double kg, BarbellSetup setup) =>
    loadableTotals(setup, shown(kg) + 1e-3).any((t) => (t - shown(kg)).abs() < 1e-3);

/// Uneven weights of a machine as stored ([Exercise.loads], kg): valid ones only, each once, lightest first.
List<double> cleanLoads(Iterable<double> loads) =>
    ({for (final kg in loads) if (kg.isFinite && kg > 0 && kg <= 1000) kg}.toList()..sort());

/// The next of [loads] up ([dir] 1) or down (−1) from [kg]; help (negative) is listed by its amount, up means less of it,
/// at last none. Null at the end of the list.
double? nextLoad(double kg, List<double> loads, int dir) {
  const eps = 1e-3;
  if (kg < 0) {
    return dir > 0
        ? -(loads.where((l) => l < -kg - eps).lastOrNull ?? 0)
        : switch (loads.where((l) => l > -kg + eps).firstOrNull) { final l? => -l, null => null };
  }
  return dir > 0 ? loads.where((l) => l > kg + eps).firstOrNull : loads.where((l) => l < kg - eps).lastOrNull;
}

/// The lighter one of [loads] closest to [goal] (the lighter of two equally close); [kg] when none is lighter.
double lighterLoad(double kg, double goal, List<double> loads) => loads
    .where((l) => l < kg - 1e-3)
    .fold<double?>(null, (a, b) => a == null || (b - goal).abs() < (a - goal).abs() - 1e-6 ? b : a) ?? kg;

/// "5 7 12,5" as typed, in the shown unit → kg; null when something in it is no weight. A comma without a space
/// after it is a decimal one.
List<double>? parseLoads(String text) {
  final parts = text.trim().split(RegExp(r'[;\s]+|,(?=\s)')).where((p) => p.isNotEmpty);
  final kg = [for (final p in parts) parseWeight(p)];
  return kg.any((v) => v == null || !v.isFinite || v <= 0 || v > 1000) ? null : cleanLoads(kg.nonNulls);
}

/// The smallest step in kg after which every one of [weights] (kg) can be loaded with the picked plates: from 80 kg
/// with 25/20/15/10 it is 10 kg (25 + 10 instead of 20 + 10 a side), not twice the smallest plate. Where no one step suits
/// all of them the heaviest counts; below the bar (another bar then) it is twice the smallest plate. Null when no
/// plates were picked.
double? platesStep(BarbellSetup? setup, Iterable<double> weights) {
  if (setup == null || setup.plates.isEmpty) return null;
  final smallest = 2 * setup.plates.reduce(min);
  final loads = {for (final w in weights) if (w > 0) shown(w)};
  if (loads.isEmpty || loads.any((w) => w < setup.bar)) return toKg(smallest);
  final heaviest = loads.reduce(max);
  final totals = loadableTotals(setup, heaviest + smallest + 1e-3);
  final steps = [for (final t in totals) if (t > heaviest + 1e-3) t - heaviest];
  bool suitsAll(double step) => loads.every((w) => totals.any((t) => (t - w - step).abs() < 1e-3));
  return toKg(steps.where(suitsAll).firstOrNull ?? steps.firstOrNull ?? smallest);
}

/// A shown weight as typed: "82,5", "2,5", "45".
String plateNum(double v) => decimal(v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

/// [setups] with [setup] for [u]; the usual bar and plates need no entry.
Map<WeightUnit, BarbellSetup> withSetup(Map<WeightUnit, BarbellSetup> setups, WeightUnit u, BarbellSetup setup) =>
    {...setups, u: setup}..removeWhere((k, v) => k == u && v.isDefault(u));

/// "Stange 20 kg · pro Seite 25 + 10 + 2,5" for [kg] with this exercise's bar and plates.
String perSideLabel(double kg, BarbellSetup setup) {
  final plates = setup.plates.isEmpty ? plateChoices[unit.value]! : setup.plates;
  final bar = '${plateNum(setup.bar)} $unitLabel';
  return switch (platesPerSide(shown(kg), bar: setup.bar, plates: plates)) {
    null => tr.platesNotLoadable(bar),
    [] => tr.platesBarOnly(bar),
    final side => tr.platesPerSide(bar, side.map(plateNum).join(' + ')),
  };
}

/// Only the plates of [perSideLabel], for the small field on the card: "25 + 10 + 2,5".
String perSideBrief(double kg, BarbellSetup setup) {
  final plates = setup.plates.isEmpty ? plateChoices[unit.value]! : setup.plates;
  return switch (platesPerSide(shown(kg), bar: setup.bar, plates: plates)) {
    null => tr.platesNotLoadableBrief,
    [] => tr.platesBarOnlyBrief,
    final side => side.map(plateNum).join(' + '),
  };
}
