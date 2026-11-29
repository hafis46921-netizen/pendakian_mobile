import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../services/recommendation_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../ticket/pencarian_basecamp_page.dart';

class DaftarGunungPage extends StatefulWidget {
  const DaftarGunungPage({super.key});

  @override
  State<DaftarGunungPage> createState() => _DaftarGunungPageState();
}

class _DaftarGunungPageState extends State<DaftarGunungPage> {
  List<dynamic> semuaGunungApi = [];
  List<dynamic> gunungTerfilter = [];
  List<dynamic> rekomendasiSaran = [];
  final TextEditingController _searchController = TextEditingController();
  String queryPencarian = "";
  bool isLoading = true;

  bool _isLoggedIn = false;
  List<dynamic> rekomendasiData = [];
  Map<String, dynamic> _rekomendasiMap = {};
  bool _isLoadingRekomendasi = false;
  bool _isRefreshingRekomendasi = false;

  @override
  void initState() {
    super.initState();
    _initPage();
  }

  Future<void> _initPage() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final loggedIn = token != null && token.isNotEmpty;

    if (mounted) {
      setState(() => _isLoggedIn = loggedIn);
    }

    await fetchDaftarGunung();

    if (loggedIn) {
      await fetchRekomendasi();
    }
  }

  dynamic _recFor(dynamic gunung) {
    final id = gunung is Map ? gunung['id']?.toString() : null;
    if (id == null) return null;
    return _rekomendasiMap[id];
  }

  double _scoreOf(dynamic gunung) {
    final rec = _recFor(gunung);
    final score = rec is Map ? rec['score'] : null;
    if (score is num) return score.toDouble();
    return -1;
  }

  bool _hasRecommendation(dynamic gunung) => _recFor(gunung) != null;

  List<dynamic> _sortByRecommendation(List<dynamic> list) {
    final sorted = List<dynamic>.from(list);
    if (_rekomendasiMap.isEmpty) return sorted;
    sorted.sort((a, b) => _scoreOf(b).compareTo(_scoreOf(a)));
    return sorted;
  }

  void _applyFilter(String query) {
    queryPencarian = query;

    List<dynamic> hasil;
    if (query.isEmpty) {
      hasil = List<dynamic>.from(semuaGunungApi);
    } else {
      hasil = semuaGunungApi
          .where(
            (gunung) => gunung['nama'].toString().toLowerCase().contains(
              query.toLowerCase(),
            ),
          )
          .toList();
    }

    gunungTerfilter = _sortByRecommendation(hasil);
  }

  Future<void> fetchRekomendasi({bool refresh = false}) async {
    if (!_isLoggedIn) return;

    setState(() {
      if (refresh) {
        _isRefreshingRekomendasi = true;
      } else {
        _isLoadingRekomendasi = true;
      }
    });

    final list = await RecommendationService.getRecommendations(
      refresh: refresh,
    );

    if (!mounted) return;

    setState(() {
      rekomendasiData = list;
      _rekomendasiMap = {
        for (final item in list)
          if (item is Map && item['id'] != null) item['id'].toString(): item,
      };
      _isLoadingRekomendasi = false;
      _isRefreshingRekomendasi = false;
      _applyFilter(queryPencarian);
    });
  }

  int get _visibleRecommendedCount =>
      semuaGunungApi.where((gunung) => _hasRecommendation(gunung)).length;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchDaftarGunung() async {
    try {
      final response = await http
          .get(Uri.parse("${ApiConfig.baseUrl}/user/gunungs"))
          .timeout(const Duration(seconds: 15));

      debugPrint("STATUS GUNUNG = ${response.statusCode}");

      if (response.statusCode == 200) {
        final decodedData = jsonDecode(response.body);

        List<dynamic> dataHasil = [];

        if (decodedData['data'] != null &&
            decodedData['data']['data'] != null) {
          dataHasil = decodedData['data']['data'];
        }

        if (!mounted) return;
        setState(() {
          semuaGunungApi = dataHasil;
          _applyFilter(queryPencarian);
          isLoading = false;
        });

        return;
      }
    } catch (e) {
      debugPrint("Koneksi API Daftar Gunung Gagal: $e");
    }

    if (!mounted) return;
    setState(() {
      semuaGunungApi = [];
      gunungTerfilter = [];
      isLoading = false;
    });
  }

  void filterGunung(String query) {
    setState(() {
      _applyFilter(query);

      if (query.isEmpty) {
        rekomendasiSaran = [];
      } else {
        rekomendasiSaran = semuaGunungApi
            .where(
              (gunung) => gunung['nama'].toString().toLowerCase().contains(
                query.toLowerCase(),
              ),
            )
            .take(3)
            .toList();
      }
    });
  }

  void _openGunungWithEvent(dynamic gunung) {
    final rec = _recFor(gunung);
    if (rec != null) {
      RecommendationService.logEvent(
        eventType: 'click',
        targetType: 'mountain',
        targetId: gunung['id'] is int
            ? gunung['id']
            : int.tryParse(gunung['id']?.toString() ?? ''),
        metadata: {
          'source_page': 'daftar-gunung',
          if (rec is Map) 'score': rec['score'],
        },
      );
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PencarianBasecampPage(gunung: gunung),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final textMuted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;
    final primary = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text(
          'Daftar Gunung',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 22,
            letterSpacing: -0.3,
            color: textPrimary,
          ),
        ),
        actions: [
          if (_isLoggedIn)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _isRefreshingRekomendasi
                  ? SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: primary,
                          ),
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: 'Perbarui rekomendasi',
                      onPressed: () => fetchRekomendasi(refresh: true),
                      icon: Icon(Icons.refresh_rounded, color: textSecondary),
                    ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              4,
              AppSpacing.page,
              12,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: filterGunung,
              style: TextStyle(fontSize: 15, color: textPrimary),
              decoration: InputDecoration(
                hintText: 'Cari gunung tujuanmu...',
                hintStyle: TextStyle(color: textMuted, fontSize: 14),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: textMuted,
                  size: 22,
                ),
                suffixIcon: queryPencarian.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          filterGunung('');
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          color: textMuted,
                          size: 20,
                        ),
                      )
                    : null,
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
                  borderSide: BorderSide(color: primary, width: 1.4),
                ),
              ),
            ),
          ),
          _buildRecommendationBanner(
            isDark: isDark,
            surface: surface,
            border: border,
            textSecondary: textSecondary,
            primary: primary,
          ),
          if (rekomendasiSaran.isNotEmpty)
            _buildSuggestionBox(
              isDark: isDark,
              surface: surface,
              border: border,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              primary: primary,
            ),
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator(color: primary))
                : gunungTerfilter.isNotEmpty
                ? ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      4,
                      AppSpacing.page,
                      24,
                    ),
                    itemCount: gunungTerfilter.length,
                    itemBuilder: (context, index) {
                      final gunung = gunungTerfilter[index];
                      return _buildGunungCard(
                        gunung: gunung,
                        isDark: isDark,
                        surface: surface,
                        border: border,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        textMuted: textMuted,
                        primary: primary,
                      );
                    },
                  )
                : _buildEmptyState(textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationBanner({
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textSecondary,
    required Color primary,
  }) {
    if (!_isLoggedIn) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          12,
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceMuted
              : AppColors.primaryContainer.withOpacity(0.45),
          borderRadius: AppRadius.mdRadius,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.primaryContainer,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 18, color: primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Login untuk melihat rekomendasi gunung yang dipersonalisasi.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final String text;
    if (_isLoadingRekomendasi) {
      text = 'Menyiapkan rekomendasi AI untukmu...';
    } else if (_visibleRecommendedCount > 0) {
      text =
          '$_visibleRecommendedCount gunung dipersonalisasi untukmu, ditandai dengan badge Rekomendasi AI.';
    } else {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        12,
      ),
      child: Row(
        children: [
          if (_isLoadingRekomendasi)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: primary),
            )
          else
            Icon(Icons.auto_awesome_rounded, size: 18, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionBox({
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required Color primary,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        0,
        AppSpacing.page,
        12,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 8),
                Text(
                  'Rekomendasi pencarian',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: border),
          ...rekomendasiSaran.map((gunungSaran) {
            final isLast = gunungSaran == rekomendasiSaran.last;
            return Column(
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      _searchController.text = gunungSaran['nama'] ?? '';
                      filterGunung(gunungSaran['nama'] ?? '');
                      rekomendasiSaran = [];
                    });
                    _openGunungWithEvent(gunungSaran);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceMuted
                                : AppColors.primaryContainer.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.terrain_rounded,
                            size: 18,
                            color: primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            gunungSaran['nama']?.toString() ?? '',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.north_east_rounded,
                          size: 16,
                          color: textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (!isLast) Divider(height: 1, indent: 58, color: border),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildGunungCard({
    required dynamic gunung,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required Color textMuted,
    required Color primary,
  }) {
    final nama = gunung['nama']?.toString() ?? 'Gunung';
    final lokasi = gunung['lokasi']?.toString() ?? 'Lokasi tidak diketahui';
    final fotoRaw = gunung['foto_utama'];
    final rec = _recFor(gunung);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.xlRadius,
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openGunungWithEvent(gunung),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 112,
                height: 140,
                child: AppNetworkImage(raw: fotoRaw, fit: BoxFit.cover),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              lokasi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (rec != null) ...[
                        const SizedBox(height: 10),
                        _buildAiBadge(rec, isDark, primary),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 58, right: 12),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiBadge(dynamic rec, bool isDark, Color primary) {
    final score = rec is Map ? rec['score'] : null;
    final matchScore = score is num ? (score * 100).round() : null;
    final reason = rec is Map ? rec['reason']?.toString() : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.primary.withOpacity(0.18)
                    : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: primary.withOpacity(isDark ? 0.25 : 0.08),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 12, color: primary),
                  const SizedBox(width: 4),
                  Text(
                    'Rekomendasi AI',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
            if (matchScore != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.accent.withOpacity(0.18)
                      : AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '$matchScore% cocok',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.accent : const Color(0xFFB45309),
                  ),
                ),
              ),
          ],
        ),
        if (reason != null && reason.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyState(Color textSecondary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.terrain_rounded,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Gunung tidak ditemukan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coba kata kunci lain untuk menemukan gunung tujuanmu.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: textSecondary.withOpacity(0.8),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
