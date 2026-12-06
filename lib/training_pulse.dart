import 'dart:async';

import 'model.dart';
import 'pulse_rest.dart';
import 'pulse_sensor.dart';

/// Owns the sensor and its sampling for the active training, not a route.
/// The training page can disappear while the plan editor is open.
class TrainingPulse {
  final Store store;
  final PulseMonitor monitor;
  final DateTime Function() _now;
  Session? _session;
  bool _autoConnect = true;
  DateTime? _lastAttempt;

  TrainingPulse(this.store, {PulseMonitor? monitor, DateTime Function()? now})
    : monitor = monitor ?? PulseMonitor(),
      _now = now ?? DateTime.now;

  void follow(Session session) {
    if (store.active != session || _session == session) return;
    if (_session != null) _stop();
    _session = session;
    _autoConnect = true;
    _lastAttempt = null;
    store.addListener(_activeChanged);
    monitor.addListener(_readingChanged);
  }

  void _activeChanged() {
    if (store.active != _session) _stop();
  }

  void _stop() {
    store.removeListener(_activeChanged);
    monitor.removeListener(_readingChanged);
    _session?.pulseRest = null;
    _session = null;
    unawaited(monitor.disconnect());
  }

  void _readingChanged() {
    final session = _session;
    if (session == null || store.active != session) return;
    final bpm = monitor.bpm;
    final now = _now();
    if (bpm != null) unawaited(store.recordActivePulse(session, bpm, now));
    refreshRecovery(session, now: now, bpm: bpm);
  }

  /// Tries the last sensor while the training screen is open, but not after
  /// manual disconnect. Editing the plan doesn't reset that choice.
  void reconnect(Session session) {
    if (_session != session ||
        !_autoConnect ||
        monitor.busy ||
        monitor.device != null) {
      return;
    }
    final now = _now();
    if (_lastAttempt case final last?
        when now.difference(last) < const Duration(seconds: 30)) {
      return;
    }
    final sensor = PulseMonitor.lastSensor;
    if (sensor == null) return;
    _lastAttempt = now;
    unawaited(monitor.connect(sensor, background: true));
  }

  Future<void> disconnect() {
    _autoConnect = false;
    return monitor.disconnect();
  }

  void enableAutoConnect() => _autoConnect = true;

  void refreshRecovery(Session session, {DateTime? now, int? bpm}) {
    if (_session != session ||
        store.active != session ||
        session.restPausedAt != null) {
      return;
    }
    final left = session.restLeft(now ?? _now());
    if (left == null) return;
    final minimum = session.restSeconds ?? 0;
    final elapsed = minimum - left;
    final reading = bpm ?? monitor.bpm;
    if (!_restUsesPulse(session)) {
      session.pulseRest = null;
      return;
    }
    if (session.pulseRest == null && (reading == null || elapsed >= minimum)) {
      return;
    }
    (session.pulseRest ??= PulseRest()).update(
      elapsed: elapsed,
      minimum: minimum,
      bpm: reading,
    );
  }

  bool _restUsesPulse(Session session) {
    ExerciseLog? last;
    DateTime? at;
    for (final log in session.exercises) {
      for (final done in log.doneAt.nonNulls) {
        if (at == null || done.isAfter(at)) (at, last) = (done, log);
      }
    }
    if (last == null) return true;
    final plan = store.workouts
        .where((w) => w.id == session.workoutId)
        .firstOrNull;
    return planEntryOf(plan, session.exercises, last)?.restPulse ?? true;
  }
}
