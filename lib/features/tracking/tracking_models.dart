import 'package:latlong2/latlong.dart';

/// Parsing angka yang aman untuk respons JSON: menerima [num] maupun
/// [String] (mis. "1000" atau "12.5") dan mengembalikan null jika tidak valid.
double? parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

/// Versi [int] dari [parseDouble].
int? parseInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    return int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt();
  }
  return null;
}

/// Konfigurasi tracking dari server.
class TrackingConfig {
  final int pingIntervalSeconds;
  final int geofenceRadiusM;
  final int maxPointsPerBatch;

  const TrackingConfig({
    this.pingIntervalSeconds = 20,
    this.geofenceRadiusM = 1000,
    this.maxPointsPerBatch = 100,
  });

  factory TrackingConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TrackingConfig();
    return TrackingConfig(
      pingIntervalSeconds:
          parseInt(json['ping_interval_seconds']) ?? 20,
      geofenceRadiusM: parseInt(json['geofence_radius_m']) ?? 1000,
      maxPointsPerBatch: parseInt(json['max_points_per_batch']) ?? 100,
    );
  }
}

/// Satu titik GPS yang siap dikirim ke backend.
class TrackingFix {
  final String clientUuid;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final DateTime recordedAt;

  TrackingFix({
    required this.clientUuid,
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    this.accuracy,
    this.altitude,
    this.speed,
  });

  LatLng get latLng => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() {
    return {
      'client_uuid': clientUuid,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'altitude': altitude,
      'speed': speed,
      'recorded_at': recordedAt.toIso8601String(),
    };
  }

  factory TrackingFix.fromJson(Map<String, dynamic> json) {
    return TrackingFix(
      clientUuid: json['client_uuid']?.toString() ?? '',
      latitude: parseDouble(json['latitude']) ?? 0,
      longitude: parseDouble(json['longitude']) ?? 0,
      accuracy: parseDouble(json['accuracy']),
      altitude: parseDouble(json['altitude']),
      speed: parseDouble(json['speed']),
      recordedAt: DateTime.tryParse(json['recorded_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Ringkasan sesi tracking yang dikembalikan server.
class TrackingSessionInfo {
  final int id;
  final String status;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final double? lastLatitude;
  final double? lastLongitude;
  final double? lastAccuracy;
  final double? lastAltitude;
  final double? lastSpeed;
  final int? lastBattery;
  final DateTime? lastRecordedAt;
  final int? startDistanceM;

  const TrackingSessionInfo({
    required this.id,
    required this.status,
    this.startedAt,
    this.endedAt,
    this.lastLatitude,
    this.lastLongitude,
    this.lastAccuracy,
    this.lastAltitude,
    this.lastSpeed,
    this.lastBattery,
    this.lastRecordedAt,
    this.startDistanceM,
  });

  bool get isActive => status == 'active';

  factory TrackingSessionInfo.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    return TrackingSessionInfo(
      id: parseInt(json['id']) ?? 0,
      status: json['status']?.toString() ?? 'ended',
      startedAt: parseDate(json['started_at']),
      endedAt: parseDate(json['ended_at']),
      lastLatitude: parseDouble(json['last_latitude']),
      lastLongitude: parseDouble(json['last_longitude']),
      lastAccuracy: parseDouble(json['last_accuracy']),
      lastAltitude: parseDouble(json['last_altitude']),
      lastSpeed: parseDouble(json['last_speed']),
      lastBattery: parseInt(json['last_battery']),
      lastRecordedAt: parseDate(json['last_recorded_at']),
      startDistanceM: parseInt(json['start_distance_m']),
    );
  }
}

/// Hasil pengecekan sebelum tracking dimulai (izin, posisi, jarak basecamp).
class StartCheckResult {
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final DateTime recordedAt;
  final double? distanceM;
  final int geofenceRadiusM;
  final int bookingId;

  const StartCheckResult({
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    required this.geofenceRadiusM,
    required this.bookingId,
    this.accuracy,
    this.altitude,
    this.speed,
    this.distanceM,
  });

  bool get isFarFromBasecamp =>
      distanceM != null && distanceM! > geofenceRadiusM;
}
