import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/tentang_view.dart';

class TentangPageUser extends StatelessWidget {
  const TentangPageUser({super.key});

  @override
  Widget build(BuildContext context) {
    return const TentangAplikasiView(fallbackRoute: '/Navbarpageuser');
  }
}
