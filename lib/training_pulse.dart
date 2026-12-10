import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:universal_ble/universal_ble.dart';

import 'model.dart';
import 'notify.dart' show setBackgroundPulse;
import 'pulse_rest.dart';
import 'pulse_sensor.dart';

/// Owns the sensor and its sampling for the active training, not a route.
/// The training page can disappear while the plan editor is open.
class TrainingPulse {
  final Store store;
  final PulseMonitor monitor;
  final DateTime Function() _now;
  final BleDevice? Function() _lastSensor;
  final bool Function() _simulated;
  Session? _session;
  AppLifecycleListener? _lifecycle;
  bool _backgroundPulse = false;
  Timer? _retry;
  Object? _picker;
  Future<bool>? _connectionAttempt;
  bool _autoConnect = true;
  DateTime? _lastAttempt;

  TrainingPulse(
    this.store, {
    PulseMonitor? monitor,
    DateTime Function()? now,
    BleDevice? Function()? lastSensor,
    bool Function()? simulated,
  }) : monitor = monitor ?? PulseMonitor(),
       _now = now ?? DateTime.now,
       _lastSensor = lastSensor ?? (() => PulseMonitor.lastSensor),
       _simulated = simulated ?? (() => false);

  void follow(Session session) {
    if (store.active != session) return;
    if (_session == session) {
      _refreshBackgroundPulse();
      _scheduleReconnect();
      return;
    }
    if (_session != null) _stop();
    _session = session;
    _autoConnect = true;
    _lastAttempt = null;
    store.addListener(_activeChanged);
    monitor.addListener(_readingChanged);
    _lifecycle = AppLifecycleListener(onResume: _resumeBackgroundPulse);
    _refreshBackgroundPulse();
    _scheduleReconnect();
  }

  void _activeChanged() {
    if (store.active != _session) {
      _stop();
    } else {
      _refreshBackgroundPulse();
    }
  }

  void _stop() {
    store.removeListener(_activeChanged);
    monitor.removeListener(_readingChanged);
    _lifecycle?.dispose();
    _lifecycle = null;
    _setBackgroundPulse(false);
    _cancelRetry();
    _picker = null;
    _session?.pulseRest = null;
    _session = null;
    unawaited(monitor.disconnect());
  }

  void _readingChanged() {
    final session = _session;
    if (session == null || store.active != session) return;
    _scheduleReconnect();
    _refreshBackgroundPulse();
    if (_simulated()) return;
    final bpm = monitor.bpm;
    final now = _now();
    if (bpm != null) unawaited(store.recordActivePulse(session, bpm, now));
    refreshRecovery(session, now: now, bpm: bpm);
  }

  void _setBackgroundPulse(bool on) {
    if (_backgroundPulse == on) return;
    _backgroundPulse = on;
    unawaited(setBackgroundPulse(on));
  }

  void _refreshBackgroundPulse() {
    if (_session == null || !_autoConnect || _simulated()) {
      _setBackgroundPulse(false);
    } else if (monitor.device != null && !monitor.busy) {
      _setBackgroundPulse(true);
    }
  }

  void _resumeBackgroundPulse() {
    final wasOn = _backgroundPulse;
    _refreshBackgroundPulse();
    if (wasOn && _backgroundPulse) unawaited(setBackgroundPulse(true));
    _scheduleReconnect();
  }

  static const _retryInterval = Duration(seconds: 30);

  void _cancelRetry() {
    _retry?.cancel();
    _retry = null;
  }

  bool get _canReconnect =>
      _session != null &&
      store.active == _session &&
      _autoConnect &&
      _picker == null &&
      !_simulated() &&
      _connectionAttempt == null &&
      !monitor.busy &&
      monitor.device == null;

  /// Use an active-session timer, even when the workout editor is on screen.
  /// Only arm it while a known strap is disconnected, and throttle failures.
  void _scheduleReconnect() {
    if (!_canReconnect) {
      _cancelRetry();
      return;
    }
    if (_retry != null || _lastSensor() == null) return;
    final elapsed = _lastAttempt == null
        ? _retryInterval
        : _now().difference(_lastAttempt!);
    final delay = elapsed < _retryInterval
        ? _retryInterval - elapsed
        : Duration.zero;
    _retry = Timer(delay, () {
      _retry = null;
      if (!_canReconnect) return;
      // The first connection needs to request the service while the app is
      // visible. An existing pulse service can cover retries in the background.
      if (!_backgroundPulse &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final sensor = _lastSensor();
      if (sensor == null) return;
      _lastAttempt = _now();
      unawaited(_connect(sensor, background: true));
    });
  }

  Future<bool> _connect(BleDevice sensor, {required bool background}) async {
    final session = _session;
    final alreadyRequested = _backgroundPulse;
    // Request Android's service before waiting for BLE discovery and
    // subscription. The Activity can move to the background during those calls.
    _setBackgroundPulse(true);
    final attempt = monitor.connect(sensor, background: background);
    _connectionAttempt = attempt;
    try {
      return await attempt;
    } finally {
      _connectionAttempt = null;
      if (_session == session && !alreadyRequested && monitor.device == null) {
        _setBackgroundPulse(false);
      }
      _scheduleReconnect();
    }
  }

  Future<void> disconnect() {
    _autoConnect = false;
    _setBackgroundPulse(false);
    _cancelRetry();
    return monitor.disconnect();
  }

  Object? beginSensorPick(Session session) {
    if (_session != session || store.active != session || _picker != null) {
      return null;
    }
    _cancelRetry();
    return _picker = Object();
  }

  Future<bool?> connectPickedSensor(Object picker, BleDevice sensor) async {
    // A canceled connection can still be unwinding. Don't let its cleanup
    // disconnect a newer attempt at the same sensor.
    if (_connectionAttempt case final attempt?) await attempt;
    if (_picker != picker ||
        _session == null ||
        store.active != _session ||
        _simulated()) {
      return null;
    }
    _autoConnect = true;
    return _connect(sensor, background: false);
  }

  void endSensorPick(Object picker) {
    if (_picker != picker) return;
    _picker = null;
    _scheduleReconnect();
  }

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
