import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/Navbar/modern_bottom_nav.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/pages/Dashboard/dashboard_page_user.dart';
import 'package:iwapi_beji/pages/Home_Page/Home_pageUser.dart';
import 'package:iwapi_beji/pages/Iwapi/IwapiUser.dart';
import 'package:iwapi_beji/pages/Profile/profile_pageUser.dart';

class NavbarPageUser extends StatefulWidget {
  const NavbarPageUser({super.key});

  @override
  State<NavbarPageUser> createState() => _NavbarPageUserState();
}

class _NavbarPageUserState extends State<NavbarPageUser> {
  int _selectedIndex = 0;

  static const List<Widget> _pages = <Widget>[
    HomePageUser(),
    DashboardPageUser(),
    IwapiUser(),
    ProfilePageUser(),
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
