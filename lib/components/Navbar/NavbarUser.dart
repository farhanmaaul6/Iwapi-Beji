import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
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
    IwapiUser(),
    ProfilePageUser(),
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
          Icon(Icons.menu_book_rounded, color: Colors.white, size: 26),
          Icon(Icons.person_rounded, color: Colors.white, size: 26),
        ],
      ),
    );
  }
}
