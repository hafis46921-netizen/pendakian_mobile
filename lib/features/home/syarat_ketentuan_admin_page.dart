import 'package:flutter/material.dart';

/// Halaman persetujuan syarat & ketentuan sebelum mengirim pengajuan
/// Admin Gunung. Mengembalikan `true` lewat Navigator.pop jika user setuju.
class SyaratKetentuanAdminPage extends StatefulWidget {
  const SyaratKetentuanAdminPage({super.key});

  @override
  State<SyaratKetentuanAdminPage> createState() =>
      _SyaratKetentuanAdminPageState();
}

class _SyaratKetentuanAdminPageState extends State<SyaratKetentuanAdminPage> {
  bool _isAgreed = false;

  static const List<String> _syarat = [
    'Pemohon adalah pengelola atau perwakilan resmi gunung yang diajukan.',
    'Data gunung (nama, lokasi, deskripsi) yang dikirim benar dan dapat dipertanggungjawabkan.',
    'Dokumen pendukung yang diunggah valid, masih berlaku, dan bukan dokumen palsu.',
    'Pengajuan akan diverifikasi oleh Super Admin dan keputusannya bersifat final.',
    'Pemohon bersedia mengelola data gunung, basecamp, dan kuota sesuai ketentuan platform.',
    'Pemohon tidak menyalahgunakan akses admin untuk kepentingan di luar pengelolaan gunung.',
    'Platform berhak menolak atau mencabut akses admin jika terjadi pelanggaran.',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: const Text(
          "Syarat & Ketentuan Admin",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Baca dan setujui ketentuan berikut sebelum mengirim pengajuan Admin Gunung.",
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: 15),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[900] : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(_syarat.length, (index) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${index + 1}. ",
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? Colors.grey[300]
                                      : const Color(0xFF2F4B7C),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _syarat[index],
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: isDark
                                        ? Colors.grey[300]
                                        : Colors.grey[800],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(isDark ? 0.15 : 0.1),
                  border: Border.all(
                    color: Colors.green.withOpacity(isDark ? 0.6 : 0.5),
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Theme(
                      data: Theme.of(context).copyWith(
                        checkboxTheme: CheckboxThemeData(
                          side: BorderSide(
                            color: isDark ? Colors.green[400]! : Colors.green,
                          ),
                        ),
                      ),
                      child: Checkbox(
                        value: _isAgreed,
                        activeColor: Colors.green,
                        checkColor: Colors.white,
                        onChanged: (value) {
                          setState(() {
                            _isAgreed = value ?? false;
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: Text(
                        "Saya menyetujui seluruh syarat dan ketentuan pengajuan Admin Gunung.",
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey[300] : Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF3A5A98)
                        : const Color(0xFF2F4B7C),
                    disabledBackgroundColor: isDark
                        ? Colors.grey[800]
                        : Colors.grey[300],
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isAgreed
                      ? () => Navigator.pop(context, true)
                      : null,
                  child: Text(
                    "Setujui & Kirim Pengajuan",
                    style: TextStyle(
                      color: _isAgreed
                          ? Colors.white
                          : (isDark ? Colors.grey[600] : Colors.grey[500]),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
