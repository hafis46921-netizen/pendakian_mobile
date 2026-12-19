import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';
import 'tracking_service.dart';

class TrackingPage extends StatefulWidget {
  final int bookingId;
  final String? bookingLabel;
  final String? basecampLabel;

  const TrackingPage({
    super.key,
    required this.bookingId,
    this.bookingLabel,
    this.basecampLabel,
  });

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  final TrackingService _service = TrackingService.instance;
  final MapController _mapController = MapController();

  bool _loading = true;
  bool _starting = false;
  bool _mapReady = false;
  bool _hasCentered = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
    _refresh();
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    if (!mounted) return;
    setState(() {});
    _maybeCenter();
  }

  Future<void> _refresh() async {
    try {
      await _service.initialize();
      final data = await _service.refreshActive();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = null;
      });

      // Jika server tidak punya tiket aktif untuk booking ini,
      // tetap tampilkan info agar user tahu penyebabnya.
      final booking = data?['booking'];
      if (booking == null && _service.sessionId == null) {
        setState(() {
          _error =
              'Tiket ini belum divalidasi (check-in) oleh admin basecamp, atau pendakian sudah selesai.';
        });
      }

      _maybeCenter();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is TrackingException ? e.message : e.toString();
      });
    }
  }

  void _maybeCenter() {
    if (!_mapReady) return;
    final point = _service.currentPoint;
    if (point == null) return;

    if (!_hasCentered) {
      _hasCentered = true;
      _mapController.move(point, 16);
    }
  }

  Future<void> _startTracking() async {
    setState(() {
      _starting = true;
      _error = null;
    });

    try {
      final check = await _service.prepareStart(
        bookingId: widget.bookingId,
        booking: _service.activeBooking,
      );

      if (!mounted) return;

      if (check.isFarFromBasecamp) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Masih jauh dari basecamp'),
            content: Text(
              'Anda terdeteksi sekitar ${_formatDistance(check.distanceM)} '
              'dari basecamp.\n\n'
              'Sebaiknya mulai tracking setelah tiba di basecamp. '
              'Tetap mulai sekarang?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tetap mulai'),
              ),
            ],
          ),
        );

        if (proceed != true) {
          setState(() => _starting = false);
          return;
        }
      }

      await _service.confirmStart(check);
      _hasCentered = false;
      _maybeCenter();
    } on TrackingException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      await _showLocationHelp(e);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _stopTracking() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hentikan tracking?'),
        content: const Text(
          'Lokasi Anda tidak akan dibagikan lagi ke admin basecamp. '
          'Pendakian tetap bisa dilanjutkan, namun admin tidak bisa '
          'melihat posisi Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hentikan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _service.stopTracking();
    if (!mounted) return;

    AppSnackbar.info(context, 'Tracking dihentikan.');
  }

  Future<void> _showLocationHelp(TrackingException error) async {
    if (!error.locationServiceDisabled && !error.permissionDeniedForever) {
      return;
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          error.locationServiceDisabled
              ? 'Aktifkan GPS'
              : 'Izin lokasi diperlukan',
        ),
        content: Text(error.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (error.locationServiceDisabled) {
                Geolocator.openLocationSettings();
              } else {
                Geolocator.openAppSettings();
              }
            },
            child: Text(
              error.locationServiceDisabled
                  ? 'Buka pengaturan lokasi'
                  : 'Buka pengaturan aplikasi',
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = _service.sessionId != null && _service.isTracking;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(title: const Text('Lacak pendakian')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : isActive
          ? _buildMapView(isDark)
          : _buildStartView(isDark),
    );
  }

  Widget _buildStartView(bool isDark) {
    final booking = _service.activeBooking;
    final basecamp = _service.basecampName ?? widget.basecampLabel;
    final gunung = _service.mountainName;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: AppRadius.xlRadius,
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.my_location_rounded,
                    size: 34,
                    color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Siap memulai pendakian?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Aktifkan tracking agar admin basecamp dapat memantau posisi Anda selama pendakian. Lokasi hanya dibagikan saat tracking aktif dan berhenti setelah Anda menekan tombol hentikan atau setelah checkout.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                if (basecamp != null || gunung != null)
                  _infoRow(
                    Icons.terrain_rounded,
                    '${gunung ?? 'Gunung'}${basecamp != null ? ' • $basecamp' : ''}',
                    isDark,
                  ),
                if (booking != null)
                  _infoRow(
                    Icons.confirmation_number_outlined,
                    booking['order_id']?.toString() ??
                        'Booking #${booking['id']}',
                    isDark,
                  ),
                if (widget.bookingLabel != null && booking == null)
                  _infoRow(
                    Icons.confirmation_number_outlined,
                    widget.bookingLabel!,
                    isDark,
                  ),
                const SizedBox(height: 22),
                PrimaryButton(
                  label: _starting ? 'Menyiapkan GPS...' : 'Mulai lacak',
                  icon: _starting ? null : Icons.play_arrow_rounded,
                  isLoading: _starting,
                  onPressed: _starting ? null : _startTracking,
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: AppRadius.mdRadius,
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: isDark ? 0.35 : 0.2),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.danger,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: TextButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Muat ulang status tiket'),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Tips: aktifkan GPS dengan akurasi tinggi dan izinkan aplikasi berjalan di latar belakang agar tracking tetap berjalan saat layar mati.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapView(bool isDark) {
    final fix = _service.lastFix;
    final basecamp = _service.basecampPoint;
    final center =
        fix?.latLng ?? basecamp ?? const LatLng(-2.548926, 118.014863);

    final markers = <Marker>[
      if (basecamp != null)
        Marker(
          point: basecamp,
          width: 46,
          height: 46,
          alignment: Alignment.center,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8),
              ],
            ),
            child: const Icon(
              Icons.home_work_rounded,
              color: AppColors.primary,
              size: 26,
            ),
          ),
        ),
      if (fix != null)
        Marker(
          point: fix.latLng,
          width: 52,
          height: 52,
          alignment: Alignment.center,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 10,
                ),
              ],
            ),
            child: const Icon(
              Icons.navigation_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 16,
            minZoom: 4,
            maxZoom: 19,
            onMapReady: () {
              setState(() => _mapReady = true);
              _maybeCenter();
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.summitgo',
              maxZoom: 19,
            ),
            if (fix != null &&
                (fix.accuracy ?? 0) > 0 &&
                (fix.accuracy ?? 0) < 200)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: fix.latLng,
                    radius: fix.accuracy ?? 0,
                    useRadiusInMeter: true,
                    color: AppColors.info.withValues(alpha: 0.10),
                    borderColor: AppColors.info.withValues(alpha: 0.35),
                    borderStrokeWidth: 1,
                  ),
                ],
              ),
            if (_service.trail.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _service.trail,
                    strokeWidth: 4,
                    color: AppColors.primary,
                    borderColor: Colors.white,
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            MarkerLayer(markers: markers),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
        Positioned(top: 14, left: 14, right: 70, child: _statusBanner(isDark)),
        Positioned(
          top: 14,
          right: 14,
          child: Material(
            color: isDark ? AppColors.darkSurface : AppColors.surface,
            shape: const CircleBorder(),
            elevation: 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                final point = _service.currentPoint;
                if (point != null && _mapReady) {
                  _mapController.move(point, 16);
                  _hasCentered = true;
                }
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                  ),
                ),
                child: Icon(
                  Icons.my_location_rounded,
                  color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                ),
              ),
            ),
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: _infoPanel(isDark)),
      ],
    );
  }

  Widget _statusBanner(bool isDark) {
    final hasPending = _service.hasPendingPoints;
    final syncing = _service.isSyncing;

    final tone = syncing
        ? BadgeTone.info
        : hasPending
        ? BadgeTone.warning
        : BadgeTone.success;
    final label = syncing
        ? 'Mengirim lokasi...'
        : hasPending
        ? 'Menunggu sinyal (${_service.pendingCount} titik)'
        : 'Tracking aktif';

    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: border),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: StatusBadge(label: label, tone: tone, compact: true),
      ),
    );
  }

  Widget _infoPanel(bool isDark) {
    final fix = _service.lastFix;
    final lastSeen = fix?.recordedAt;
    final accuracy = fix?.accuracy;
    final altitude = fix?.altitude;
    final speed = fix?.speed;
    final distance = _service.distanceFromBasecampM;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: border),
          left: BorderSide(color: border),
          right: BorderSide(color: border),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkBorder
                      : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _service.basecampName ??
                            widget.basecampLabel ??
                            'Pendakian aktif',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: textPrimary,
                        ),
                      ),
                      if (_service.mountainName != null)
                        Text(
                          _service.mountainName!,
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                    ],
                  ),
                ),
                const StatusBadge(
                  label: 'Live',
                  tone: BadgeTone.success,
                  compact: true,
                  icon: Icons.circle,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceMuted
                    : AppColors.surfaceMuted,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      _metric(
                        'Akurasi',
                        accuracy == null
                            ? '-'
                            : '±${accuracy.toStringAsFixed(0)} m',
                        isDark,
                      ),
                      _metric(
                        'Altitude',
                        altitude == null
                            ? '-'
                            : '${altitude.toStringAsFixed(0)} m',
                        isDark,
                      ),
                      _metric(
                        'Kecepatan',
                        speed == null ? '-' : '${speed.toStringAsFixed(1)} m/s',
                        isDark,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _metric(
                        'Jarak basecamp',
                        distance == null ? '-' : _formatDistance(distance),
                        isDark,
                      ),
                      _metric(
                        'Update terakhir',
                        lastSeen == null ? '-' : _formatTime(lastSeen),
                        isDark,
                      ),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
                ],
              ),
            ),
            if (_service.hasPendingPoints) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: isDark ? 0.14 : 0.1),
                  borderRadius: AppRadius.mdRadius,
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: isDark ? 0.3 : 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 18,
                      color: isDark
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFFB45309),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_service.pendingCount} titik tersimpan di perangkat dan akan dikirim saat sinyal kembali.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Hentikan tracking',
              icon: Icons.stop_circle_outlined,
              variant: AppButtonVariant.danger,
              onPressed: _stopTracking,
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, bool isDark) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, bool isDark) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDistance(double? meters) {
    if (meters == null) return '-';
    if (meters < 1000) return '${meters.toStringAsFixed(0)} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  String _formatTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}
