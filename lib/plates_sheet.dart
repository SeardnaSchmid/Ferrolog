import 'package:flutter/material.dart';

import 'language.dart';
import 'loading.dart';
import 'model.dart' show isBarbell;
import 'units.dart';

/// What was picked in [showPlatesSheet]: [barbell] false for a machine, dumbbells or a cable; the setup stays saved.
typedef PlatesChoice = ({BarbellSetup setup, bool barbell});

/// [barbell] as stored for exercise [name]: null when the name says the same.
bool? barbellChoice(String name, bool barbell) => barbell == isBarbell(name) ? null : barbell;

/// Sheet to pick the bar and the plates there are for exercise [name], or that it has none ([barbell] is what holds
/// now), with what [kg] takes on each side as an example. [note] says where the choice applies. Null when closed
/// without saving.
Future<PlatesChoice?> showPlatesSheet(
  BuildContext context, {
  required String name,
  required BarbellSetup? setup,
  required bool barbell,
  required double kg,
  String? note,
}) {
  final u = unit.value;
  final usual = plateChoices[u]!;
  var plates = barbell;
  var bar = setup?.bar ?? barChoices[u]!.first;
  final bars = {...barChoices[u]!, bar}.toList()..sort((a, b) => b.compareTo(a));
  final sizes = {...usual, ...?setup?.plates}.toList()..sort((a, b) => b.compareTo(a));
  final on = {...(setup == null || setup.plates.isEmpty ? usual : setup.plates)};
  BarbellSetup picked() => BarbellSetup.of(bar, sizes.where(on.contains), u);

  return showModalBottomSheet<PlatesChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final c = Theme.of(context).colorScheme;
      final small = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
      return StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr.platesTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(name, style: small),
                const SizedBox(height: 16),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (value, label) in [(true, tr.platesWith), (false, tr.platesWithout)])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(label),
                      selected: plates == value,
                      onSelected: (_) => setSheet(() => plates = value),
                    ),
                ]),
                const SizedBox(height: 16),
                if (!plates) Text(tr.platesNoneHint(tr.loadStep), style: small) else ...[
                  Text(tr.platesBar, style: small),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final b in bars)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text('${plateNum(b)} $unitLabel'),
                        selected: b == bar,
                        onSelected: (_) => setSheet(() => bar = b),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  Text(tr.platesAvailable, style: small),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final p in sizes)
                      FilterChip(
                        label: Text(plateNum(p)),
                        selected: on.contains(p),
                        // The last one stays: without any plate there's nothing to load.
                        onSelected: on.length == 1 && on.contains(p)
                            ? null
                            : (v) => setSheet(() => v ? on.add(p) : on.remove(p)),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text(tr.platesStepHint, style: small),
                  if (kg > 0) ...[
                    const SizedBox(height: 16),
                    Text(weightLabel(kg), style: small),
                    Text(perSideLabel(kg, picked()),
                        key: const Key('platesPreview'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ],
                if (note != null) ...[const SizedBox(height: 12), Text(note, style: small)],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.pop(context, (setup: picked(), barbell: plates)), child: Text(tr.save)),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
