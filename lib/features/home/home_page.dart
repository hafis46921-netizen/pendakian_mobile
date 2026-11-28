import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../ticket/pencarian_basecamp_page.dart';
import 'daftar_gunung_page.dart';
import '../../api_config.dart';
import '../../services/recommendation_service.dart';
import 'dart:async';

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
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> getUser() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');

    if (!mounted) return;

    if (token != null) {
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

    final data = await getGunung();

    if (mounted) {
      setState(() {
        semuaGunungData = data;
        _isApiLoading = false;
      });
    }
  }

  Future<List<dynamic>> getGunung() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');

      Map<String, String> headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .get(Uri.parse("${ApiConfig.baseUrl}/user/gunungs"), headers: headers)
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final decodedData = jsonDecode(response.body);

        if (decodedData is Map && decodedData.containsKey('data')) {
          final paginationData = decodedData['data'];

          if (paginationData is Map && paginationData.containsKey('data')) {
            return List<dynamic>.from(paginationData['data']);
          }
        }

        if (decodedData is List) {
          return List<dynamic>.from(decodedData);
        }
      }
    } catch (e) {
      debugPrint("Koneksi API Gagal: $e");
    }
    return [];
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

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HEADER AREA & SEARCH BAR (PERBAIKAN: Tinggi disesuaikan)
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height:
                      250, // PERBAIKAN: Dinaikkan ke 250 agar Search Bar tidak terpotong hero banner
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1E3A8A), Color(0xFF2F4B7C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(200, 25),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Image.asset(
                              'assets/images/logosummitgo.png',
                              height: 35,
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.notifications_none_outlined,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Halo, Mau Mendaki Kemana?",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withOpacity(0.7),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month_outlined,
                                    color: Colors.white70,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _getFormattedDate(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // SEARCH BAR OVERLAY PORTAL
                        CompositedTransformTarget(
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
                                          MediaQuery.of(context).size.width -
                                          40,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.15,
                                            ),
                                            blurRadius: 10,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: rekomendasiSaran.map((
                                          gunungSaran,
                                        ) {
                                          return ListTile(
                                            dense: true,
                                            leading: const Icon(
                                              Icons.location_on_outlined,
                                              size: 16,
                                              color: Colors.blue,
                                            ),
                                            title: Text(
                                              gunungSaran['nama'] ?? "",
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                            subtitle: Text(
                                              gunungSaran['lokasi'] ?? "",
                                              style: const TextStyle(
                                                fontSize: 10,
                                              ),
                                            ),
                                            trailing: const Icon(
                                              Icons.arrow_forward_ios,
                                              size: 10,
                                              color: Colors.grey,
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
                                                      PencarianBasecampPage(
                                                        gunung: gunungSaran,
                                                      ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.1),
                                ),
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: filterRekomendasi,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: "Cari destinasi gunungmu...",
                                  hintStyle: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white.withOpacity(0.6),
                                  ),
                                  border: InputBorder.none,
                                  icon: const Icon(
                                    Icons.search,
                                    color: Colors.white70,
                                    size: 22,
                                  ),
                                  suffixIcon: queryPencarian.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(
                                            Icons.clear,
                                            color: Colors.white70,
                                            size: 18,
                                          ),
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
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),

            // 2. BANNER HERO
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Transform(
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(0.06),
                    alignment: FractionalOffset.center,
                    child: Container(
                      height: 200,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.22),
                            blurRadius: 25,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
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
                                  const Center(
                                    child: Text(
                                      "Banner Wisata Pendaki Gunung",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      bannerImages.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 3.5),
                        height: 5,
                        width: _currentPage == index ? 22 : 5,
                        decoration: BoxDecoration(
                          color: _currentPage == index
                              ? const Color(0xFF2F4B7C)
                              : Colors.grey[isDark ? 700 : 300],
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // 2b. REKOMENDASI UNTUKMU (AI)
            if (isLoggedIn &&
                (rekomendasiData.isNotEmpty || _isRekomendasiLoading)) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Color(0xFF2F4B7C),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "Rekomendasi untukmu",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF2F4B7C),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            "Dipilih berdasarkan profil & riwayat pendakianmu",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: "Perbarui rekomendasi",
                      onPressed: _isRekomendasiLoading
                          ? null
                          : () => _fetchRekomendasi(refresh: true),
                      icon: _isRekomendasiLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (_isRekomendasiLoading)
                const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: rekomendasiData.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      return _buildRekomendasiCard(
                        context,
                        rekomendasiData[index],
                        isDark,
                      );
                    },
                  ),
                ),
              const SizedBox(height: 25),
            ],

            // 3. DAFTAR GUNUNG TEXT HEADER & LIHAT SEMUA (PERBAIKAN: Digabung jadi Row)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    // <--- BUNGKUS DENGAN EXPANDED
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Daftar Gunung",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF2F4B7C),
                          ),
                        ),
                        Text(
                          "Nikmati pengalaman mendaki yang tak tergantikan",
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                          maxLines:
                              1, // Tambahkan ini agar rapi jadi 1 baris berakhiran ... jika kepanjangan
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(
                    width: 10,
                  ), // Beri jarak sedikit antara teks dan tombol
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DaftarGunungPage(),
                        ),
                      );
                    },
                    child: const Text(
                      "Lihat semua",
                      style: TextStyle(
                        color: Color(0xFF2F4B7C),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),

            // 4. GRID DAFTAR GUNUNG
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: _isApiLoading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40.0),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : semuaGunungData.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 30.0),
                      child: Center(
                        child: Text(
                          "Tidak ada data gunung aktif dari database.",
                          style: TextStyle(
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      itemCount: semuaGunungData.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: 0.7,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 10,
                          ),
                      itemBuilder: (context, index) {
                        return gunungCardNew(context, semuaGunungData[index]);
                      },
                    ),
            ),
            // PERBAIKAN EXTRA: Jarak aman terbawah agar GridView tidak terpotong main navigation HP
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildFotoGunung(dynamic raw, bool isDark) {
    if (raw == null || raw.toString().isEmpty || raw.toString() == "null") {
      return Image.asset("assets/images/puncak_ciremai.jpg", fit: BoxFit.cover);
    }
    if (raw.toString().startsWith('assets/')) {
      return Image.asset(raw.toString(), fit: BoxFit.cover);
    }
    return Image.network(
      "${ApiConfig.storageUrl}/storage/$raw",
      fit: BoxFit.cover,
      errorBuilder: (context, e, s) => Container(
        color: isDark ? Colors.grey[800] : Colors.grey[200],
        child: Icon(Icons.image, color: Colors.grey[400]),
      ),
    );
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

    return GestureDetector(
      onTap: () => _openGunungWithEvent(item, 'home'),
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 95,
                  width: double.infinity,
                  child: _buildFotoGunung(item['foto_utama'], isDark),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 10,
                          color: Color(0xFF2F4B7C),
                        ),
                        SizedBox(width: 3),
                        Text(
                          "Rekomendasi AI",
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2F4B7C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (matchScore != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E03B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        "$matchScore%",
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2F4B7C),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 11,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          lokasi.isNotEmpty ? lokasi : "-",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? Colors.grey[400]
                                : const Color(0xFF666666),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (reason != null && reason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.25,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget gunungCardNew(BuildContext context, dynamic data) {
    String nama = data['nama'] ?? "Gunung";
    String lokasi = (data['lokasi']?.toString().trim().isNotEmpty ?? false)
        ? data['lokasi']
        : "Lokasi belum tersedia";
    dynamic fotoUtamaRaw = data['foto_utama'];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rec = _recFor(data);

    return GestureDetector(
      onTap: () => _openGunungWithEvent(data, 'home-grid'),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.2 : 0.02),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(8),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: _buildFotoGunung(fotoUtamaRaw, isDark),
                    ),
                  ),
                  if (rec != null)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E03B),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 8,
                              color: Color(0xFF2F4B7C),
                            ),
                            SizedBox(width: 2),
                            Text(
                              "AI",
                              style: TextStyle(
                                fontSize: 7.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2F4B7C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.0,
                  vertical: 4.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      nama,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: isDark ? Colors.white : const Color(0xFF1E3A8A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lokasi,
                      style: TextStyle(
                        fontSize: 9,
                        color: isDark
                            ? Colors.grey[400]
                            : const Color(0xFF666666),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
