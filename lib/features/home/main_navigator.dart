import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../widgets/floating_bottom_nav.dart';
import '../auth/login_page.dart';
import 'history_page.dart';
import 'home_page.dart';
import 'pendaftaran_admin_page.dart';
import 'profil_page.dart';

class MainNavigation extends StatefulWidget {
  final int initialIndex;

  const MainNavigation({super.key, this.initialIndex = 0});

  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late int _currentIndex;

  static const List<FloatingNavItem> _navItems = [
    FloatingNavItem(
      label: 'Beranda',
      icon: CupertinoIcons.house,
      activeIcon: CupertinoIcons.house_fill,
    ),
    FloatingNavItem(
      label: 'Transaksi',
      icon: CupertinoIcons.ticket,
      activeIcon: CupertinoIcons.ticket_fill,
    ),
    FloatingNavItem(
      label: 'Admin',
      icon: CupertinoIcons.person_badge_plus,
      activeIcon: CupertinoIcons.person_badge_plus_fill,
    ),
    FloatingNavItem(
      label: 'Profil',
      icon: CupertinoIcons.person_circle,
      activeIcon: CupertinoIcons.person_circle_fill,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  final List<Widget> _pages = const [
    HomePage(),
    HistoryPage(),
    PendaftaranAdminGunungPage(),
    ProfilePage(),
  ];

  // Fungsi navigasi dengan pengecekan token login.
  void _onItemTapped(int index) async {
    HapticFeedback.selectionClick();

    if (index == 1 || index == 2 || index == 3) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        if (!mounted) return;
        Navigator.push(
          context,
          CupertinoPageRoute(builder: (context) => const LoginPage()),
        );
        return;
      }
    }

    setState(() {
      _currentIndex = index;
    });
  }

  Future<void> _openChatbot() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    if (!mounted) return;

    if (token == null || token.isEmpty) {
      Navigator.push(
        context,
        CupertinoPageRoute(builder: (context) => const LoginPage()),
      );
      return;
    }

    Navigator.pushNamed(context, '/chatbot');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Konten tetap bisa scroll di bawah kapsul navbar yang tembus pandang.
      extendBody: true,
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: FloatingBottomNav(
        items: _navItems,
        currentIndex: _currentIndex,
        onItemTap: _onItemTapped,
        onChatbotTap: _openChatbot,
      ),
    );
  }
}
