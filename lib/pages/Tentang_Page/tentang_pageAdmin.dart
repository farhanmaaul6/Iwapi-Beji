import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/tentang_view.dart';

class TentangPageAdmin extends StatelessWidget {
  const TentangPageAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    return const TentangAplikasiView(fallbackRoute: '/Navbarpageadmin');
  }
}
