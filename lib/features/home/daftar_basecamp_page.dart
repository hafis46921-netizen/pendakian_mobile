import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../../widgets/status_badge.dart';
import '../ticket/katalog_peralatan_page.dart';
import '../ticket/registrasi_tiket_page.dart';

enum BasecampPurpose { booking, sewa }

/// Daftar seluruh basecamp.
///
/// - `BasecampPurpose.booking` dipakai menu "Jalur Pendakian" dan langsung
///   mengarah ke registrasi tiket.
/// - `BasecampPurpose.sewa` dipakai menu "Sewa Alat": pilih basecamp dulu,
///   lalu tampilkan katalog perlengkapan milik basecamp tersebut.
class DaftarBasecampPage extends StatefulWidget {
  const DaftarBasecampPage({
    super.key,
    this.purpose = BasecampPurpose.booking,
    this.kategori,
  });

  final BasecampPurpose purpose;
  final String? kategori;

  @override
  State<DaftarBasecampPage> createState() => _DaftarBasecampPageState();
}

class _DaftarBasecampPageState extends State<DaftarBasecampPage> {
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _allBasecamps = [];
  List<dynamic> _visibleBasecamps = [];
  Map<String, String> _gunungNames = {};
  final Map<int, int> _categoryCounts = {};

  bool _isLoading = true;
  String _query = '';

  bool get _isSewa => widget.purpose == BasecampPurpose.sewa;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);

    final gunungs = await CatalogService.getGunungs(
      forceRefresh: forceRefresh,
    );
    final basecamps = await CatalogService.getBasecamps(
      forceRefresh: forceRefresh,
    );

    final names = <String, String>{
      for (final g in gunungs)
        if (g is Map && g['id'] != null)
          g['id'].toString(): g['nama']?.toString() ?? 'Gunung',
    };

    var visible = List<dynamic>.from(basecamps);
    final counts = <int, int>{};

    if (_isSewa && widget.kategori != null) {
      final results = await Future.wait(
        basecamps.map((basecamp) async {
          if (basecamp is! Map) return 0;
          final id = int.tryParse(basecamp['id']?.toString() ?? '');
          if (id == null) return 0;

          final items = await CatalogService.getPeralatan(
            id,
            forceRefresh: forceRefresh,
          );
          final count = items
              .where((item) => item['category'] == widget.kategori)
              .length;
          if (count > 0 && mounted) counts[id] = count;
          return count;
        }),
      );

      final allowedIds = <int>{};
      for (var i = 0; i < results.length; i++) {
        if (results[i] > 0 && basecamps[i] is Map) {
          final id = int.tryParse(basecamps[i]['id']?.toString() ?? '');
          if (id != null) allowedIds.add(id);
        }
      }
      visible = basecamps
          .where(
            (basecamp) =>
                basecamp is Map &&
                allowedIds.contains(int.tryParse(basecamp['id'].toString())),
          )
          .toList();
    }

    if (!mounted) return;
    setState(() {
      _allBasecamps = visible;
      _gunungNames = names;
      _categoryCounts
        ..clear()
        ..addAll(counts);
      _isLoading = false;
      _applyFilter(_query);
    });
  }

  void _applyFilter(String query) {
    final q = query.toLowerCase().trim();
    _query = query;
    if (q.isEmpty) {
      _visibleBasecamps = List<dynamic>.from(_allBasecamps);
      return;
    }

    _visibleBasecamps = _allBasecamps.where((basecamp) {
      if (basecamp is! Map) return false;
      final name = basecamp['nama']?.toString().toLowerCase() ?? '';
      final location = basecamp['lokasi']?.toString().toLowerCase() ?? '';
      final gunung = _gunungName(basecamp).toLowerCase();
      return name.contains(q) || location.contains(q) || gunung.contains(q);
    }).toList();
  }

  String _gunungName(dynamic basecamp) {
    if (basecamp is! Map) return 'Gunung';
    return _gunungNames[basecamp['gunung_id']?.toString()] ?? 'Gunung';
  }

  void _openBasecamp(dynamic basecamp) {
    if (basecamp is! Map) return;
    final gunungName = _gunungName(basecamp);
    final basecampName = 'Basecamp ${basecamp['nama'] ?? 'Unknown'}';
    final price = CatalogService.formatRupiah(basecamp['harga_tiket']);
    final basecampId = int.tryParse(basecamp['id']?.toString() ?? '') ?? 0;

    if (_isSewa) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => KatalogPeralatanPage(
            basecamp: Map<String, dynamic>.from(basecamp),
            gunungName: gunungName,
            initialCategory: widget.kategori,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RegistrasiTiketPage(
          gunungData: {
            'basecamp_id': basecampId,
            'basecamp_nama': basecampName,
            'nama': gunungName,
            'tarif_weekday': price,
            'tarif_weekend': price,
            'image': basecamp['foto_utama'],
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: Text(_isSewa ? 'Pilih Basecamp' : 'Jalur Pendakian'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoading ? null : () => _load(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isSewa
                        ? (widget.kategori == null
                              ? 'Pilih basecamp untuk melihat perlengkapan yang tersedia.'
                              : 'Basecamp yang menyediakan ${widget.kategori}.')
                        : 'Pilih basecamp resmi lalu lanjutkan registrasi pendakian.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSearch(isDark),
                ],
              ),
            ),
            Expanded(child: _buildBody(isDark)),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _applyFilter(value)),
      style: TextStyle(fontSize: 14, color: textPrimary),
      decoration: InputDecoration(
        hintText: 'Cari basecamp atau gunung...',
        hintStyle: TextStyle(fontSize: 14, color: textSecondary),
        prefixIcon: Icon(LucideIcons.search, size: 19, color: textSecondary),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                icon: Icon(LucideIcons.x, size: 18, color: textSecondary),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _applyFilter(''));
                },
              ),
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.mdRadius,
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdRadius,
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdRadius,
          borderSide: BorderSide(color: AppColors.primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_visibleBasecamps.isEmpty) {
      return _EmptyState(
        isDark: isDark,
        title: _isSewa && widget.kategori != null
            ? 'Belum ada basecamp dengan ${widget.kategori}'
            : 'Belum ada basecamp tersedia',
        message: _isSewa
            ? 'Coba pilih kategori lain atau kembali lagi nanti.'
            : 'Basecamp akan muncul di sini setelah ditambahkan admin.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
      itemCount: _visibleBasecamps.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _BasecampListCard(
          basecamp: _visibleBasecamps[index],
          gunungName: _gunungName(_visibleBasecamps[index]),
          isDark: isDark,
          isSewa: _isSewa,
          toolCount: _categoryCounts[
              int.tryParse(_visibleBasecamps[index]['id']?.toString() ?? '')],
          onTap: () => _openBasecamp(_visibleBasecamps[index]),
        );
      },
    );
  }
}

class _BasecampListCard extends StatelessWidget {
  const _BasecampListCard({
    required this.basecamp,
    required this.gunungName,
    required this.isDark,
    required this.isSewa,
    required this.onTap,
    this.toolCount,
  });

  final dynamic basecamp;
  final String gunungName;
  final bool isDark;
  final bool isSewa;
  final int? toolCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;
    final primary = isDark ? const Color(0xFF7DB5E3) : AppColors.primary;

    final name = basecamp['nama']?.toString() ?? 'Basecamp';
    final location = basecamp['lokasi']?.toString() ?? '';
    final price = CatalogService.formatRupiah(basecamp['harga_tiket']);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgRadius,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            border: Border.all(color: border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 84,
                  height: 84,
                  child: AppNetworkImage(
                    raw: basecamp['foto_utama'],
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Basecamp $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Icon(LucideIcons.chevronRight, size: 18, color: muted),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      gunungName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: textSecondary),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          price,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          '/ orang',
                          style: TextStyle(fontSize: 10, color: muted),
                        ),
                        if (isSewa && toolCount != null)
                          StatusBadge(
                            label: '$toolCount alat',
                            tone: BadgeTone.info,
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.isDark,
    required this.title,
    required this.message,
  });

  final bool isDark;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.mapPin,
                size: 32,
                color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5, color: textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
