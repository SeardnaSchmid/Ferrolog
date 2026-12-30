import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:universal_ble/universal_ble.dart';

import 'language.dart';
import 'main.dart' show prefs;

const _heartRateService = '180d';
const _heartRateMeasurement = '2a37';

int? heartRateFromMeasurement(List<int> data) {
  if (data.length < 2) return null;
  final flags = data.first;
  // A sensor which reports contact explicitly must detect skin contact.
  if (flags & 0x06 == 0x04) return null;
  final wide = flags & 1 != 0;
  if (wide && data.length < 3) return null;
  final bpm = data[1] | (wide ? data[2] << 8 : 0);
  return bpm > 0 ? bpm : null;
}

ScanFilter _sensorFilter() => ScanFilter(
  withServices: [_heartRateService],
  withNamePrefix: ['Helio', 'Amazfit Helio'],
);

/// What to call [device]: some sensors don't send a name.
String pulseSensorName(BleDevice device) => switch (device.name) {
  final name? when name.isNotEmpty => name,
  _ => tr.pulseUnnamed,
};

Future<BleDevice?> pickPulseSensor(BuildContext context) {
  if (kIsWeb) {
    // The browser chooser must open directly from the user's tap.
    return UniversalBle.requestDevice(
      scanFilter: _sensorFilter(),
      platformConfig: PickerPlatformConfig(
        web: WebOptions(optionalServices: [_heartRateService]),
      ),
    );
  }
  return showModalBottomSheet<BleDevice>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _PulseSensorPicker(),
  );
}

class _PulseSensorPicker extends StatefulWidget {
  const _PulseSensorPicker();

  @override
  State<_PulseSensorPicker> createState() => _PulseSensorPickerState();
}

class _PulseSensorPickerState extends State<_PulseSensorPicker> {
  final devices = <String, BleDevice>{};
  late final StreamSubscription<BleDevice> scan;
  late final Future<void> started;
  Future<void>? stopping;
  Timer? timeout;
  bool searching = true;
  bool failed = false;
  bool selecting = false;

  @override
  void initState() {
    super.initState();
    scan = UniversalBle.scanStream.listen((device) {
      if (mounted) setState(() => devices[device.deviceId] = device);
    });
    started = UniversalBle.startScan(
      scanFilter: _sensorFilter(),
      platformConfig: PlatformConfig(
        android: AndroidOptions(requestLocationPermission: false),
      ),
    );
    unawaited(watchScan());
  }

  Future<void> watchScan() async {
    try {
      await started;
      if (!mounted) return;
      timeout = Timer(const Duration(seconds: 12), () async {
        await stop();
        if (mounted) setState(() => searching = false);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          searching = false;
          failed = true;
        });
      }
    }
  }

  Future<void> stop() => stopping ??= stopScan();

  Future<void> stopScan() async {
    try {
      await started;
      await UniversalBle.stopScan();
    } catch (_) {
      // Permission may have been denied or the adapter may have turned off.
    }
  }

  @override
  void dispose() {
    timeout?.cancel();
    unawaited(scan.cancel());
    unawaited(stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(tr.pulseSensor),
          subtitle: Text(
            failed
                ? tr.pulseScanFailed
                : searching
                ? tr.pulseSearching
                : devices.isEmpty
                ? tr.pulseNoDevices
                : tr.pulseChooseSensor,
          ),
        ),
        if (searching) const LinearProgressIndicator(),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final device in devices.values)
                ListTile(
                  leading: const Icon(Icons.monitor_heart_outlined),
                  title: Text(pulseSensorName(device)),
                  // Several sensors around, e.g. in the gym: which one was it last time?
                  subtitle: device.deviceId == PulseMonitor.lastSensor?.deviceId
                      ? Text(tr.pulseLastUsed)
                      : null,
                  onTap: selecting
                      ? null
                      : () async {
                          setState(() => selecting = true);
                          timeout?.cancel();
                          await stop();
                          if (context.mounted &&
                              ModalRoute.of(context)?.isCurrent == true) {
                            Navigator.pop(context, device);
                          }
                        },
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One Bluetooth pulse connection. Heart-rate notifications time
/// out independently of the Bluetooth connection (e.g. strap removed).
class PulseMonitor extends ChangeNotifier {
  /// The sensor connected last, to connect to it again by itself. The browser only connects from a tap.
  static const _lastId = 'pulse.sensorId', _lastName = 'pulse.sensorName';
  static BleDevice? get lastSensor => switch (prefs.getString(_lastId)) {
    final id? when !kIsWeb => BleDevice(deviceId: id, name: prefs.getString(_lastName)),
    _ => null,
  };

  static const _sampleTimeout = Duration(seconds: 5);
  BleDevice? device;
  StreamSubscription<bool>? _connection;
  StreamSubscription<Uint8List>? _measurements;
  Timer? _expires;
  final Stopwatch _sampleAge = Stopwatch();
  int? _bpm;
  bool _closed = false;
  bool busy = false;

  /// Trying the last sensor in the background: nothing to show yet, and a tap may pick another.
  bool trying = false;

  /// Connected, or connecting to a sensor the user picked.
  bool get active => device != null && !trying;

  int? get bpm => _sampleAge.elapsed < _sampleTimeout ? _bpm : null;

  Future<bool> connect(BleDevice selected, {bool background = false}) async {
    if (_closed || busy || device != null) return false;
    busy = true;
    trying = background;
    device = selected;
    notifyListeners();
    final id = selected.deviceId;
    try {
      await UniversalBle.connect(id, timeout: const Duration(seconds: 12));
      if (_closed || device != selected) return false;
      await UniversalBle.discoverServices(id);
      if (_closed || device != selected) return false;
      _connection = UniversalBle.connectionStream(id).listen((connected) {
        if (!connected) unawaited(disconnect());
      });
      _measurements = UniversalBle.characteristicValueStream(
        id,
        _heartRateMeasurement,
        serviceId: _heartRateService,
      ).listen(_receive);
      await UniversalBle.subscribeNotifications(
        id,
        _heartRateService,
        _heartRateMeasurement,
      );
      if (_closed || device != selected) return false;
      busy = false;
      trying = false;
      await prefs.setString(_lastId, id);
      // Without a name, forget the one of the sensor before it.
      if (selected.name case final name?) {
        await prefs.setString(_lastName, name);
      } else {
        await prefs.remove(_lastName);
      }
      if (!_closed) notifyListeners();
      return true;
    } catch (_) {
      if (device == selected) await disconnect();
      return false;
    } finally {
      // Given up while connecting: don't leave the link open.
      if (_closed || device?.deviceId != id) await _disconnectDevice(id);
    }
  }

  void _receive(Uint8List data) {
    _expires?.cancel();
    _sampleAge
      ..reset()
      ..start();
    _bpm = heartRateFromMeasurement(data);
    if (_bpm != null) {
      _expires = Timer(_sampleTimeout, () {
        _bpm = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> disconnect() async {
    final id = device?.deviceId;
    if (id == null) return;
    device = null;
    trying = false;
    busy = true;
    _bpm = null;
    _expires?.cancel();
    final connection = _connection;
    final measurements = _measurements;
    _connection = null;
    _measurements = null;
    if (!_closed) notifyListeners();
    await connection?.cancel();
    await measurements?.cancel();
    await _disconnectDevice(id);
    busy = false;
    if (!_closed) notifyListeners();
  }

  Future<void> _disconnectDevice(String id) async {
    try {
      await UniversalBle.disconnect(id);
    } catch (_) {
      // Already disconnected or Bluetooth was turned off.
    }
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(disconnect());
    super.dispose();
  }
}
