import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/Navbar/modern_bottom_nav.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/pages/Dashboard/dashboard_page_admin.dart';
import 'package:iwapi_beji/pages/Home_Page/home_pageAdmin.dart';
import 'package:iwapi_beji/pages/Iwapi/IwapiAdmin.dart';
import 'package:iwapi_beji/pages/Profile/profile_pageAdmin.dart';
import 'package:iwapi_beji/pages/add_page.dart';

class NavbarPageAdmin extends StatefulWidget {
  const NavbarPageAdmin({super.key});

  @override
  State<NavbarPageAdmin> createState() => _NavbarPageAdminState();
}

class _NavbarPageAdminState extends State<NavbarPageAdmin> {
  int _selectedIndex = 0;

  static const List<Widget> _pages = <Widget>[
    HomePageAdmin(),
    DashboardPageAdmin(),
    AddPage(),
    IwapiAdmin(),
    ProfilePageAdmin(),
  ];

  static const List<ModernNavItem> _navItems = <ModernNavItem>[
    ModernNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    ModernNavItem(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
      label: 'Dashboard',
    ),
    ModernNavItem(
      icon: Icons.person_add_outlined,
      activeIcon: Icons.person_add_alt_1_rounded,
      label: 'Tambah',
    ),
    ModernNavItem(
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      label: 'Tentang',
    ),
    ModernNavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: ModernBottomNavBar(
        currentIndex: _selectedIndex,
        items: _navItems,
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}
