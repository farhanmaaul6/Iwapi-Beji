import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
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
    AddPage(),
    IwapiAdmin(),
    ProfilePageAdmin(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: CurvedNavigationBar(
        index: _selectedIndex,
        height: 62,
        backgroundColor: AppTheme.surfaceBg,
        color: AppTheme.primaryBlue,
        buttonBackgroundColor: AppTheme.deepBlue,
        animationDuration: const Duration(milliseconds: 300),
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
        items: const [
          Icon(Icons.home_rounded, color: Colors.white, size: 26),
          Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 26),
          Icon(Icons.menu_book_rounded, color: Colors.white, size: 26),
          Icon(Icons.person_rounded, color: Colors.white, size: 26),
        ],
      ),
    );
  }
}
