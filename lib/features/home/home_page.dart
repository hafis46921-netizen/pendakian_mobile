import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/catalog_service.dart';
import '../../services/promo_service.dart';
import '../../services/recommendation_service.dart';
import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/equipment_category.dart';
import '../../utils/image_helper.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import '../notification/notification_bell.dart';
import '../ticket/pencarian_basecamp_page.dart';
import 'daftar_basecamp_page.dart';
import 'daftar_gunung_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // --- BANNER SLIDER CONTROLLER ---
  final PageController _pageController = PageController(initialPage: 0);
  int _currentPage = 0;
  Timer? _timer;

  // --- PROMO CAROUSEL ---
  final PageController _promoPageController = PageController();
  List<Map<String, dynamic>> _promos = [];
  int _promoIndex = 0;
  Timer? _promoTimer;

  // --- USER STATES ---
  String name = "Pendaki";
  String email = "pendaki@email.com";
  bool isLoggedIn = false;
  bool _isApiLoading = true;

  // --- SEARCH & RECOMMENDATION STATES ---
  final TextEditingController _searchController = TextEditingController();
  final OverlayPortalController _tooltipController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();

  List<dynamic> semuaGunungData = [];
  List<dynamic> semuaBasecampData = [];
  List<Map<String, dynamic>> semuaPeralatanData = [];
  List<dynamic> rekomendasiSaran = [];
  String queryPencarian = "";

  // --- DATA REKOMENDASI AI ---
  List<dynamic> rekomendasiData = [];
  Map<String, dynamic> _rekomendasiMap = {};
  bool _isRekomendasiLoading = false;

  final List<String> bannerImages = [
    "assets/images/puncak_ciremai.jpg",
    "assets/images/gunung_prau.jpg",
    "assets/images/puncak_ciremai.jpg",
  ];

  @override
  void initState() {
    super.initState();
    getUser().then((_) {
      initFetchSemuaGunung();
    });
    _fetchPromos();

    _timer = Timer.periodic(const Duration(seconds: 3), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_currentPage < bannerImages.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }

      if (_pageController.hasClients &&
          _pageController.position.haveDimensions) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeIn,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _promoTimer?.cancel();
    _pageController.dispose();
    _promoPageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchPromos() async {
    final promos = await PromoService.getPromos();
    if (!mounted || promos.isEmpty) return;
    setState(() {
      _promos = promos;
      _promoIndex = 0;
    });
    _startPromoTimer();
  }

  void _startPromoTimer() {
    _promoTimer?.cancel();
    if (_promos.length <= 1) return;
    _promoTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_promoPageController.hasClients) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      final next = (_promoIndex + 1) % _promos.length;
      _promoPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _copyPromoCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    AppSnackbar.info(context, 'Kode promo $code disalin.');
  }

  Future<void> getUser() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = await SessionService.token();

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      setState(() {
        isLoggedIn = true;
        name = prefs.getString('name') ?? "Pendaki";
        email = prefs.getString('email') ?? "pendaki@email.com";
      });
      _fetchRekomendasi();
    } else {
      setState(() {
        isLoggedIn = false;
      });
    }
  }

  Future<void> _fetchRekomendasi({bool refresh = false}) async {
    if (!isLoggedIn) return;

    setState(() => _isRekomendasiLoading = true);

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
      _isRekomendasiLoading = false;
    });
  }

  dynamic _recFor(dynamic gunung) {
    final id = gunung is Map ? gunung['id']?.toString() : null;
    if (id == null) return null;
    return _rekomendasiMap[id];
  }

  void _openGunungWithEvent(dynamic gunung, String sourcePage) {
    final rec = _recFor(gunung);
    if (rec != null) {
      RecommendationService.logEvent(
        eventType: 'click',
        targetType: 'mountain',
        targetId: gunung['id'] is int
            ? gunung['id']
            : int.tryParse(gunung['id']?.toString() ?? ''),
        metadata: {
          'source_page': sourcePage,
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

  String _getFormattedDate() {
    final now = DateTime.now();
    final hari = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];
    final bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Juni',
      'Juli',
      'Agust',
      'Sept',
      'Okt',
      'Nov',
      'Des',
    ];

    String namaHari = hari[now.weekday % 7];
    String namaBulan = bulan[now.month - 1];

    return "$namaHari, ${now.day} $namaBulan";
  }

  Future<void> initFetchSemuaGunung() async {
    setState(() {
      _isApiLoading = true;
    });

    final gunungs = await CatalogService.getGunungs();
    final basecamps = await CatalogService.getBasecamps();
    final peralatan = await CatalogService.getAllPeralatan();

    if (!mounted) return;
    setState(() {
      semuaGunungData = gunungs;
      semuaBasecampData = basecamps;
      semuaPeralatanData = peralatan;
      _isApiLoading = false;
    });
  }

  List<dynamic> _basecampsForGunung(dynamic gunung) {
    final id = gunung is Map ? gunung['id']?.toString() : null;
    if (id == null) return const [];
    return semuaBasecampData
        .where(
          (basecamp) =>
              basecamp is Map && basecamp['gunung_id']?.toString() == id,
        )
        .toList();
  }

  int _minBasecampPrice(List<dynamic> basecamps) {
    var min = 0;
    for (final basecamp in basecamps) {
      if (basecamp is! Map) continue;
      final price = CatalogService.parsePrice(basecamp['harga_tiket']);
      if (price > 0 && (min == 0 || price < min)) min = price;
    }
    return min;
  }

  void filterRekomendasi(String query) {
    setState(() {
      queryPencarian = query;
      if (query.isEmpty) {
        rekomendasiSaran = [];
        _tooltipController.hide();
      } else {
        rekomendasiSaran = semuaGunungData
            .where(
              (gunung) => gunung['nama'].toString().toLowerCase().contains(
                query.toLowerCase(),
              ),
            )
            .take(3)
            .toList();

        if (rekomendasiSaran.isNotEmpty) {
          _tooltipController.show();
        } else {
          _tooltipController.hide();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(isDark, textPrimary, textSecondary),
              const SizedBox(height: AppSpacing.lg),
              _buildStatusBanner(isDark, textPrimary, textSecondary),
              const SizedBox(height: AppSpacing.xxl),
              if (_promos.isNotEmpty) ...[
                _buildPromoSection(isDark),
                const SizedBox(height: AppSpacing.xxl),
              ],
              _buildQuickActions(isDark, textPrimary, textSecondary),
              const SizedBox(height: AppSpacing.xxl),
              _buildRentalCategories(isDark, textPrimary, textSecondary),
              const SizedBox(height: AppSpacing.xxl),
              if (isLoggedIn &&
                  (rekomendasiData.isNotEmpty || _isRekomendasiLoading))
                _buildRekomendasiSection(isDark, textPrimary, textSecondary),
              _buildGunungSection(
                isDark,
                textPrimary,
                textSecondary,
                surface,
                border,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark, Color textPrimary, Color textSecondary) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $name 👋',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.calendarDays,
                          size: 14,
                          color: textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _getFormattedDate(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const NotificationBell(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Mau mendaki ke mana hari ini?',
            style: TextStyle(fontSize: 14, color: textSecondary, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildSearchBar(isDark, surface, border, textPrimary, textSecondary),
        ],
      ),
    );
  }

  Widget _buildSearchBar(
    bool isDark,
    Color surface,
    Color border,
    Color textPrimary,
    Color textSecondary,
  ) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _tooltipController,
        overlayChildBuilder: (BuildContext context) {
          return CompositedTransformFollower(
            link: _layerLink,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 8),
            child: Align(
              alignment: Alignment.topLeft,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width:
                      MediaQuery.of(context).size.width - (AppSpacing.page * 2),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: AppRadius.lgRadius,
                    border: Border.all(color: border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: rekomendasiSaran.map((gunungSaran) {
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.smRadius,
                        ),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 
                              isDark ? 0.2 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            LucideIcons.mountain,
                            size: 18,
                            color: isDark
                                ? const Color(0xFF93C5FD)
                                : AppColors.primary,
                          ),
                        ),
                        title: Text(
                          gunungSaran['nama'] ?? "",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          gunungSaran['lokasi'] ?? "",
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                        trailing: Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: textSecondary,
                        ),
                        onTap: () {
                          setState(() {
                            _searchController.clear();
                            rekomendasiSaran = [];
                            queryPencarian = "";
                          });
                          _tooltipController.hide();
                          FocusScope.of(context).unfocus();

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  PencarianBasecampPage(gunung: gunungSaran),
                            ),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            border: Border.all(color: border),
            boxShadow: AppShadows.soft(Colors.black),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: filterRekomendasi,
            style: TextStyle(color: textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Cari jalur gunung atau alat...',
              hintStyle: TextStyle(fontSize: 14, color: textSecondary),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              prefixIcon: Icon(
                LucideIcons.search,
                color: textSecondary,
                size: 20,
              ),
              suffixIcon: queryPencarian.isNotEmpty
                  ? IconButton(
                      icon: Icon(LucideIcons.x, color: textSecondary, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        filterRekomendasi("");
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final statusItems = _statusJalurItems();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: AppRadius.xlRadius,
          border: Border.all(color: border),
          boxShadow: AppShadows.soft(Colors.black),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.xl),
              ),
              child: Stack(
                children: [
                  SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: bannerImages.length,
                      onPageChanged: (int page) {
                        setState(() {
                          _currentPage = page;
                        });
                      },
                      itemBuilder: (context, index) {
                        return Image.asset(
                          bannerImages[index],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                color: isDark
                                    ? AppColors.darkSurfaceMuted
                                    : AppColors.fieldFill,
                                alignment: Alignment.center,
                                child: Icon(
                                  LucideIcons.image,
                                  color: textSecondary,
                                ),
                              ),
                        );
                      },
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.05),
                            Colors.black.withValues(alpha: 0.55),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const StatusBadge(
                          label: 'SummitGo',
                          tone: BadgeTone.warning,
                          icon: LucideIcons.sparkles,
                          compact: true,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Jelajahi gunung favoritmu',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cek status jalur, kuota, dan siapkan pendakianmu.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Status Jalur Pendakian',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(
                          bannerImages.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(left: 4),
                            height: 6,
                            width: _currentPage == index ? 18 : 6,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? AppColors.primary
                                  : (isDark
                                        ? AppColors.darkBorder
                                        : AppColors.border),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isApiLoading)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Memuat status jalur...',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (statusItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Belum ada data jalur dari server.',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    )
                  else
                    ...statusItems.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildStatusRow(
                          item['name'] as String,
                          item['detail'] as String,
                          item['tone'] as BadgeTone,
                          item['label'] as String,
                          isDark,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, Object>> _statusJalurItems() {
    if (semuaGunungData.isEmpty) return const [];

    final items = <Map<String, Object>>[];
    for (var i = 0; i < semuaGunungData.length && i < 3; i++) {
      final gunung = semuaGunungData[i];
      if (gunung is! Map) continue;

      final name = gunung['nama']?.toString() ?? 'Gunung';
      final isOpen = CatalogService.isGunungOpen(gunung);
      final basecamps = _basecampsForGunung(gunung);
      final minPrice = _minBasecampPrice(basecamps);

      final String label;
      final String detail;
      final BadgeTone tone;

      if (!isOpen) {
        label = 'Jalur Ditutup';
        detail = 'Jalur sedang ditutup untuk pendakian';
        tone = BadgeTone.danger;
      } else if (basecamps.isEmpty) {
        label = 'Belum Ada Basecamp';
        detail = 'Basecamp belum terdaftar untuk gunung ini';
        tone = BadgeTone.warning;
      } else {
        label = 'Jalur Dibuka';
        detail = minPrice > 0
            ? '${basecamps.length} basecamp • tiket mulai ${CatalogService.formatRupiah(minPrice)}'
            : '${basecamps.length} basecamp tersedia';
        tone = BadgeTone.success;
      }

      items.add({'name': name, 'tone': tone, 'label': label, 'detail': detail});
    }
    return items;
  }

  Widget _buildStatusRow(
    String name,
    String detail,
    BadgeTone tone,
    String label,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceMuted : AppColors.surfaceMuted,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(label: label, tone: tone, compact: true),
        ],
      ),
    );
  }

  Widget _buildQuickActions(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Mulai Petualangan',
            subtitle: 'Pilih layanan yang kamu butuhkan',
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _buildQuickActionCard(
                  isDark: isDark,
                  icon: LucideIcons.mountain,
                  title: 'Gunung',
                  subtitle: 'Eksplor destinasi',
                  color: AppColors.primary,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DaftarGunungPage(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _buildQuickActionCard(
                  isDark: isDark,
                  icon: Icons.alt_route_rounded,
                  title: 'Jalur Pendakian',
                  subtitle: 'Cek rute & basecamp',
                  color: AppColors.info,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DaftarBasecampPage(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.lgRadius,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: AppRadius.lgRadius,
          border: Border.all(color: border),
          boxShadow: AppShadows.soft(Colors.black),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.2 : 0.1),
                borderRadius: AppRadius.mdRadius,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textSecondary, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRentalCategories(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    final categories = _rentalCategories();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Sewa Alat',
            subtitle: 'Pilih basecamp lalu lihat perlengkapannya',
          ),
          const SizedBox(height: AppSpacing.md),
          if (_isApiLoading)
            _buildRentalLoading(isDark)
          else if (categories.isEmpty)
            _buildRentalEmpty(isDark)
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = (constraints.maxWidth - AppSpacing.md) / 2;
                return Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: categories
                      .map(
                        (c) => SizedBox(
                          width: itemWidth,
                          child: _buildCategoryCard(c, isDark),
                        ),
                      )
                      .toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  List<_CategoryItem> _rentalCategories() {
    final grouped = <String, int>{};
    for (final item in semuaPeralatanData) {
      final category = item['category']?.toString();
      if (category == null || category.isEmpty) continue;
      grouped[category] = (grouped[category] ?? 0) + 1;
    }

    final colors = [
      AppColors.primary,
      AppColors.info,
      AppColors.accent,
      AppColors.success,
    ];

    final result = <_CategoryItem>[];
    var index = 0;
    for (final entry in grouped.entries) {
      if (index >= 4) break;
      result.add(
        _CategoryItem(
          entry.key,
          equipmentCategoryIcon(entry.key),
          colors[index % colors.length],
          count: entry.value,
        ),
      );
      index++;
    }
    return result;
  }

  Widget _buildRentalLoading(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Text('Memuat perlengkapan...', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildRentalEmpty(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.package,
            size: 22,
            color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Belum ada perlengkapan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Basecamp belum menambahkan alat untuk disewa.',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(_CategoryItem item, bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.lgRadius,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => DaftarBasecampPage(
                purpose: BasecampPurpose.sewa,
                kategori: item.label,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: isDark ? 0.18 : 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, size: 20, color: item.color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.count > 0
                          ? '${item.count} perlengkapan'
                          : 'Lihat pilihan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPromoSection(bool isDark) {
    return Column(
      key: const ValueKey('home-promo-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: SectionHeader(
            title: 'Promo untuk pendakianmu',
            subtitle: 'Penawaran spesial yang sedang berlangsung',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 208,
          child: PageView.builder(
            controller: _promoPageController,
            itemCount: _promos.length,
            onPageChanged: (index) => setState(() => _promoIndex = index),
            itemBuilder: (context, index) {
              final promo = _promos[index];
              final kode = PromoService.kodePromo(promo);
              final gambar = PromoService.gambar(promo);
              final berlaku = PromoService.masaBerlaku(promo);
              final judul = PromoService.judul(promo);
              final deskripsi = PromoService.deskripsi(promo);

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                child: ClipRRect(
                  borderRadius: AppRadius.lgRadius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (gambar != null)
                        AppNetworkImage(raw: gambar, fit: BoxFit.cover),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.primary.withValues(alpha: 0.96),
                              AppColors.primary.withValues(alpha: 0.72),
                              Colors.black.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3E03B),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                PromoService.labelDiskon(promo),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF244275),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              judul,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Text(
                                deskripsi,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ),
                            if (berlaku != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'Berlaku sampai $berlaku',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                if (kode.isNotEmpty)
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => _copyPromoCode(kode),
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                kode,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.8,
                                                  color: Color(0xFFF3E03B),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              LucideIcons.copy,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                if (kode.isNotEmpty)
                                  const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF244275),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const DaftarGunungPage(),
                                      ),
                                    );
                                  },
                                  child: const Text(
                                    'Klaim Promo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_promos.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_promos.length, (index) {
              final active = index == _promoIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.primary
                      : (isDark
                            ? AppColors.darkBorder
                            : AppColors.border),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildRekomendasiSection(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: SectionHeader(
              title: 'Rekomendasi untukmu',
              subtitle: 'Dipilih berdasarkan profil & riwayat pendakianmu',
              trailing: IconButton(
                tooltip: 'Perbarui rekomendasi',
                onPressed: _isRekomendasiLoading
                    ? null
                    : () => _fetchRekomendasi(refresh: true),
                icon: _isRekomendasiLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        LucideIcons.refreshCw,
                        size: 18,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_isRekomendasiLoading)
            const SizedBox(
              height: 140,
              child: Center(child: CircularProgressIndicator()),
            )
          else
            SizedBox(
              height: 224,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                itemCount: rekomendasiData.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) {
                  return _buildRekomendasiCard(
                    context,
                    rekomendasiData[index],
                    isDark,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGunungSection(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color surface,
    Color border,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Daftar Gunung',
            subtitle: 'Temukan destinasi pendakian terbaik',
            actionLabel: 'Lihat semua',
            onAction: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DaftarGunungPage(),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          if (_isApiLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (semuaGunungData.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: AppRadius.lgRadius,
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  Icon(LucideIcons.mountain, size: 36, color: textSecondary),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum ada data gunung aktif.',
                    style: TextStyle(fontSize: 13, color: textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemCount: semuaGunungData.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.78,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
              ),
              itemBuilder: (context, index) {
                return _buildGunungCard(
                  context,
                  semuaGunungData[index],
                  isDark,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildFotoGunung(dynamic raw, bool isDark) {
    return AppNetworkImage(raw: raw, fit: BoxFit.cover);
  }

  Widget _buildRekomendasiCard(
    BuildContext context,
    dynamic item,
    bool isDark,
  ) {
    final score = item['score'];
    final matchScore = score is num ? (score * 100).round() : null;
    final reason = item['reason']?.toString();
    final nama = item['nama'] ?? "Gunung";
    final lokasi = item['lokasi']?.toString() ?? "";
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return GestureDetector(
      onTap: () => _openGunungWithEvent(item, 'home'),
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: AppRadius.lgRadius,
          border: Border.all(color: border),
          boxShadow: AppShadows.soft(Colors.black),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 110,
                  width: double.infinity,
                  child: _buildFotoGunung(item['foto_utama'], isDark),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: StatusBadge(
                    label: 'Rekomendasi AI',
                    tone: BadgeTone.primary,
                    icon: LucideIcons.sparkles,
                    compact: true,
                  ),
                ),
                if (matchScore != null)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: StatusBadge(
                      label: '$matchScore%',
                      tone: BadgeTone.warning,
                      compact: true,
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.mapPin,
                          size: 12,
                          color: textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            lokasi.isNotEmpty ? lokasi : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (reason != null && reason.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        reason,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGunungCard(BuildContext context, dynamic data, bool isDark) {
    final nama = data['nama'] ?? "Gunung";
    final lokasi = (data['lokasi']?.toString().trim().isNotEmpty ?? false)
        ? data['lokasi']
        : "Lokasi belum tersedia";
    final fotoUtamaRaw = data['foto_utama'];
    final rec = _recFor(data);
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return InkWell(
      onTap: () => _openGunungWithEvent(data, 'home-grid'),
      borderRadius: AppRadius.lgRadius,
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: AppRadius.lgRadius,
          border: Border.all(color: border),
          boxShadow: AppShadows.soft(Colors.black),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildFotoGunung(fotoUtamaRaw, isDark),
                  if (rec != null)
                    const Positioned(
                      top: 10,
                      left: 10,
                      child: StatusBadge(
                        label: 'AI Pick',
                        tone: BadgeTone.warning,
                        icon: LucideIcons.sparkles,
                        compact: true,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 12, color: textSecondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          lokasi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryItem {
  const _CategoryItem(this.label, this.icon, this.color, {this.count = 0});

  final String label;
  final IconData icon;
  final Color color;
  final int count;
}
