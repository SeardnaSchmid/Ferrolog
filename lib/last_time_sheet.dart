import 'package:flutter/material.dart';

import 'language.dart';
import 'live_logging.dart';
import 'model.dart';

/// The sheet behind the field "Letztes Mal": the previous result's date, then every set at its own position, and the
/// reserve if it was answered. Only to read, like the field; the plan's targets are on the card.
Future<void> showLastTimeSheet(BuildContext context, LastResult last) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final small = TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant);
        final log = last.log;
        final [date, ...sets] = lastDetail(last);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr.fieldLast, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(log.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(date, style: small),
                  const SizedBox(height: 12),
                  for (final line in log.cardio ? [lastSummary(log)] : sets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(line, style: const TextStyle(fontSize: 16)),
                    ),
                  if (log.rir case final r?) ...[
                    const SizedBox(height: 4),
                    Text(rirLabel(r, timed: log.timed), style: small),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
