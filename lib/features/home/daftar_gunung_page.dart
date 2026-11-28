import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../ticket/pencarian_basecamp_page.dart';
import '../../api_config.dart';
import '../../services/recommendation_service.dart';

class DaftarGunungPage extends StatefulWidget {
  const DaftarGunungPage({super.key});

  @override
  State<DaftarGunungPage> createState() => _DaftarGunungPageState();
}

class _DaftarGunungPageState extends State<DaftarGunungPage> {
  List<dynamic> semuaGunungApi = [];
  List<dynamic> gunungTerfilter = [];
  List<dynamic> rekomendasiSaran =
      []; // Menyimpan list rekomendasi saat mengetik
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

      print("STATUS GUNUNG = ${response.statusCode}");
      print("BODY GUNUNG = ${response.body}");

      if (response.statusCode == 200) {
        final decodedData = jsonDecode(response.body);

        List<dynamic> dataHasil = [];

        if (decodedData['data'] != null &&
            decodedData['data']['data'] != null) {
          dataHasil = decodedData['data']['data'];
        }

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
        rekomendasiSaran = []; // Kosongkan jika kolom pencarian kosong
      } else {
        // Ambil maksimal 3-4 gunung sebagai "Rekomendasi Cepat" di bawah search bar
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

  Widget _buildRecommendationBanner(bool isDark, Color cardColor) {
    if (!_isLoggedIn) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2F4B7C).withOpacity(isDark ? 0.25 : 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.auto_awesome, size: 16, color: Color(0xFF2F4B7C)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Login untuk melihat rekomendasi gunung yang dipersonalisasi.",
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.grey[300] : const Color(0xFF2F4B7C),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final String text;
    if (_isLoadingRekomendasi) {
      text = "Menyiapkan rekomendasi AI...";
    } else if (_visibleRecommendedCount > 0) {
      text =
          "$_visibleRecommendedCount gunung dipersonalisasi untukmu, ditandai dengan badge Rekomendasi AI.";
    } else {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
      child: Row(
        children: [
          if (_isLoadingRekomendasi)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(Icons.auto_awesome, size: 16, color: Color(0xFF2F4B7C)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.grey[400] : const Color(0xFF2F4B7C),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiBadge(dynamic rec, bool isDark) {
    final score = rec is Map ? rec['score'] : null;
    final matchScore = score is num ? (score * 100).round() : null;
    final reason = rec is Map ? rec['reason']?.toString() : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF2F4B7C).withOpacity(isDark ? 0.35 : 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 10,
                    color: Color(0xFF2F4B7C),
                  ),
                  const SizedBox(width: 3),
                  const Text(
                    "Rekomendasi AI",
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2F4B7C),
                    ),
                  ),
                ],
              ),
            ),
            if (matchScore != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E03B),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  "$matchScore% cocok",
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2F4B7C),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (reason != null && reason.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.3,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ],
      ],
    );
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

    // Pola warna khas iOS Sistem Gray & Backgrounds
    final iosBgColor = isDark
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
    final iosCardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final iosSearchColor = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFF767680).withOpacity(0.12);
    final iosDividerColor = isDark
        ? const Color(0xFF38383A)
        : const Color(0xFFE5E5EA);

    return Scaffold(
      backgroundColor: iosBgColor,
      appBar: AppBar(
        title: const Text(
          "Daftar Gunung",
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 17,
            letterSpacing: -0.41, // Karakteristik font San Francisco iOS
          ),
        ),
        centerTitle: true,
        backgroundColor: iosCardColor,
        foregroundColor: isDark ? Colors.white : Colors.black,
        elevation: 0,
        actions: [
          if (_isLoggedIn)
            _isRefreshingRekomendasi
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: "Perbarui rekomendasi",
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: () => fetchRekomendasi(refresh: true),
                  ),
        ],
        // Garis batas tipis di bawah AppBar khas iOS
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(color: iosDividerColor, height: 0.5),
        ),
      ),
      body: Column(
        children: [
          // Search Bar Bergaya Cupertino / iOS
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: filterGunung,
              style: TextStyle(
                fontSize: 16,
                color: isDark ? Colors.white : Colors.black,
              ),
              decoration: InputDecoration(
                hintText: "Cari gunung...",
                hintStyle: TextStyle(
                  color: isDark
                      ? Colors.grey[500]
                      : const Color(0xFF3C3C43).withOpacity(0.6),
                  fontSize: 16,
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: isDark
                      ? Colors.grey[500]
                      : const Color(0xFF3C3C43).withOpacity(0.6),
                  size: 20,
                ),
                suffixIcon: queryPencarian.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          filterGunung("");
                        },
                        child: Icon(
                          Icons.cancel, // Menggunakan icon silang penuh ala iOS
                          color: isDark ? Colors.grey[400] : Colors.grey[500],
                          size: 18,
                        ),
                      )
                    : null,
                filled: true,
                fillColor: iosSearchColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    10,
                  ), // Sudut melengkung halus persegi khas iOS
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          _buildRecommendationBanner(isDark, iosCardColor),

          // Panel Rekomendasi Instan / Suggestion Box bergaya iOS Menu
          if (rekomendasiSaran.isNotEmpty)
            Container(
              // GANTI INI:
              // margin: const EdgeInsets.symmetric(horizontal: 16, bottom: 12),

              // MENJADI INI:
              margin: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
              decoration: BoxDecoration(
                color: iosCardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: iosDividerColor, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "Rekomendasi untukmu:",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(color: iosDividerColor, height: 0.5),
                  ...rekomendasiSaran.map((gunungSaran) {
                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                          leading: const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: Colors.blueAccent,
                          ),
                          title: Text(
                            gunungSaran['nama'] ?? "",
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios,
                            size: 12,
                            color: Colors.grey[400],
                          ),
                          onTap: () {
                            setState(() {
                              _searchController.text = gunungSaran['nama'];
                              filterGunung(gunungSaran['nama']);
                              rekomendasiSaran = [];
                            });

                            _openGunungWithEvent(gunungSaran);
                          },
                        ),
                        if (gunungSaran != rekomendasiSaran.last)
                          Padding(
                            padding: const EdgeInsets.only(left: 50.0),
                            child: Container(
                              color: iosDividerColor,
                              height: 0.5,
                            ),
                          ),
                      ],
                    );
                  }),
                ],
              ),
            ),

          // Daftar Utama Gunung
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator.adaptive(),
                  ) // Menggunakan loading bawaan sistem (iOS spinner jika di iPhone)
                : gunungTerfilter.isNotEmpty
                ? ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    itemCount: gunungTerfilter.length,
                    itemBuilder: (context, index) {
                      final gunung = gunungTerfilter[index];
                      String nama = gunung['nama'] ?? "Gunung";
                      String lokasi = gunung['lokasi'] ?? "Tidak Diketahui";
                      dynamic fotoRaw = gunung['foto_utama'];
                      final rec = _recFor(gunung);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: iosCardColor,
                          borderRadius: BorderRadius.circular(
                            14,
                          ), // Sudut card lebih halus
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(
                                isDark ? 0.3 : 0.04,
                              ),
                              blurRadius: 12,
                              offset: const Offset(
                                0,
                                4,
                              ), // Bayangan halus menyebar ke bawah
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openGunungWithEvent(gunung),
                          child: Row(
                            children: [
                              // Wadah Gambar Terpotong Presisi
                              SizedBox(
                                width: 100,
                                height: 148,
                                child:
                                    (fotoRaw == null ||
                                        fotoRaw.toString().isEmpty)
                                    ? Image.asset(
                                        "assets/images/puncak_ciremai.jpg",
                                        fit: BoxFit.cover,
                                      )
                                    : fotoRaw.toString().startsWith('assets/')
                                    ? Image.asset(
                                        fotoRaw.toString(),
                                        fit: BoxFit.cover,
                                      )
                                    : Image.network(
                                        "${ApiConfig.baseUrl.replaceAll('/api', '')}/storage/$fotoRaw",
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, e, s) =>
                                            Container(
                                              color: isDark
                                                  ? Colors.grey[800]
                                                  : Colors.grey[200],
                                              child: Icon(
                                                Icons.image,
                                                color: Colors.grey[400],
                                              ),
                                            ),
                                      ),
                              ),

                              // Detail Informasi Khas Premium iOS Layout
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(14.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        nama,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF1C1C1E),
                                          letterSpacing: -0.24,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.location_on,
                                            size: 13,
                                            color: Colors.grey[400],
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              lokasi,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: isDark
                                                    ? Colors.grey[400]
                                                    : const Color(0xFF8E8E93),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (rec != null) ...[
                                        const SizedBox(height: 8),
                                        _buildAiBadge(rec, isDark),
                                      ],
                                    ],
                                  ),
                                ),
                              ),

                              // Chevron panah tipis penunjuk jalan masuk
                              Padding(
                                padding: const EdgeInsets.only(right: 16.0),
                                child: Icon(
                                  Icons.arrow_forward_ios,
                                  size: 13,
                                  color: isDark
                                      ? Colors.grey[600]
                                      : const Color(0xFFC7C7CC),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : Center(
                    child: Text(
                      "Gunung tidak ditemukan",
                      style: TextStyle(color: Colors.grey[500], fontSize: 15),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
