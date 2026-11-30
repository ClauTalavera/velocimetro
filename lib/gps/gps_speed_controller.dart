import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

enum GpsStatus {
  idle,
  requestingPermission,
  serviceDisabled,
  denied,
  deniedForever,
  searching,
  tracking,
}

class GpsSpeedController extends ChangeNotifier {
  static const double _movingThresholdMps = 0.4;
  static const double _maxPlausibleJumpMeters = 80;

  GpsStatus status = GpsStatus.idle;
  String? errorMessage;

  bool useKmh = true;
  double rawSpeedMps = 0;
  double displaySpeedMps = 0;
  double maxSpeedMps = 0;
  double distanceMeters = 0;
  double accuracyMeters = 0;
  double headingDegrees = 0;
  double altitudeMeters = 0;
  double? latitude;
  double? longitude;
  int satelliteFixQuality = 0;

  DateTime? _tripStartedAt;
  Duration movingDuration = Duration.zero;
  DateTime? _lastMovingTick;
  Position? _lastTrustedPosition;
  StreamSubscription<Position>? _subscription;
  Timer? _smoothTimer;

  bool get hasFix => status == GpsStatus.tracking;
  bool get isGpsReady =>
      status == GpsStatus.tracking || status == GpsStatus.searching;

  double get speedInUnit {
    final value = displaySpeedMps * (useKmh ? 3.6 : 2.236936);
    return value < 0 ? 0 : value;
  }

  double get maxSpeedInUnit => maxSpeedMps * (useKmh ? 3.6 : 2.236936);

  double get averageSpeedInUnit {
    final seconds = movingDuration.inMilliseconds / 1000.0;
    if (seconds < 1 || distanceMeters < 1) return 0;
    final mps = distanceMeters / seconds;
    return mps * (useKmh ? 3.6 : 2.236936);
  }

  String get unitLabel => useKmh ? 'km/h' : 'mph';

  double get gaugeMax => useKmh ? 240 : 150;

  Future<void> start() async {
    errorMessage = null;
    status = GpsStatus.requestingPermission;
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        status = GpsStatus.serviceDisabled;
        notifyListeners();
        await Geolocator.openLocationSettings();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        status = GpsStatus.denied;
        notifyListeners();
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        status = GpsStatus.deniedForever;
        notifyListeners();
        return;
      }

      status = GpsStatus.searching;
      notifyListeners();
      await WakelockPlus.enable();

      _smoothTimer?.cancel();
      _smoothTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
        final delta = rawSpeedMps - displaySpeedMps;
        if (delta.abs() < 0.01) return;
        displaySpeedMps += delta * 0.18;
        if (displaySpeedMps < 0) displaySpeedMps = 0;
        notifyListeners();
      });

      await _subscription?.cancel();
      _subscription = Geolocator.getPositionStream(
        locationSettings: _locationSettings(),
      ).listen(_onPosition, onError: _onError);
    } catch (error) {
      errorMessage = error.toString();
      status = GpsStatus.searching;
      notifyListeners();
    }
  }

  void _onPosition(Position position) {
    final gpsSpeed = position.speed;
    final speedAccuracy = position.speedAccuracy;
    accuracyMeters = position.accuracy;
    headingDegrees = position.heading >= 0 ? position.heading : headingDegrees;
    altitudeMeters = position.altitude;
    latitude = position.latitude;
    longitude = position.longitude;
    satelliteFixQuality = _qualityFromAccuracy(position.accuracy);

    var nextSpeed = gpsSpeed.isFinite && gpsSpeed > 0 ? gpsSpeed : 0.0;
    if (speedAccuracy > 0 && speedAccuracy > 4 && nextSpeed < 1.5) {
      nextSpeed = 0;
    }
    if (position.accuracy > 35 && nextSpeed < 2) {
      nextSpeed = 0;
    }
    rawSpeedMps = nextSpeed;

    if (status != GpsStatus.tracking) {
      status = GpsStatus.tracking;
      _tripStartedAt ??= DateTime.now();
    }

    final now = DateTime.now();
    if (nextSpeed >= _movingThresholdMps) {
      if (_lastMovingTick != null) {
        movingDuration += now.difference(_lastMovingTick!);
      }
      _lastMovingTick = now;
      if (nextSpeed > maxSpeedMps) maxSpeedMps = nextSpeed;
    } else {
      _lastMovingTick = null;
    }

    final previous = _lastTrustedPosition;
    if (previous != null && position.accuracy <= 25) {
      final jump = Geolocator.distanceBetween(
        previous.latitude,
        previous.longitude,
        position.latitude,
        position.longitude,
      );
      final elapsed = position.timestamp.difference(previous.timestamp);
      final plausible = jump <= math.max(
        _maxPlausibleJumpMeters,
        (nextSpeed * elapsed.inMilliseconds / 1000.0) + 12,
      );
      if (plausible && jump >= 0.8) {
        distanceMeters += jump;
      }
    }
    if (position.accuracy <= 25) {
      _lastTrustedPosition = position;
    }

    notifyListeners();
  }

  void _onError(Object error) {
    errorMessage = error.toString();
    status = GpsStatus.searching;
    notifyListeners();
  }

  int _qualityFromAccuracy(double accuracy) {
    if (accuracy <= 5) return 4;
    if (accuracy <= 12) return 3;
    if (accuracy <= 25) return 2;
    if (accuracy <= 50) return 1;
    return 0;
  }

  void toggleUnit() {
    useKmh = !useKmh;
    notifyListeners();
  }

  void resetTrip() {
    maxSpeedMps = rawSpeedMps;
    distanceMeters = 0;
    movingDuration = Duration.zero;
    _tripStartedAt = DateTime.now();
    _lastMovingTick = null;
    _lastTrustedPosition = null;
    notifyListeners();
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  LocationSettings _locationSettings() {
    if (kIsWeb) {
      return const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(milliseconds: 400),
        forceLocationManager: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 0,
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _smoothTimer?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }
}
