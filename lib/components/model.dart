class Pengurus {
  String id;
  final String nama;
  final String alamat;
  final String? noHp;
  final String jenisUsaha;
  final String perizinan;
  final String? fotoUrl;

  Pengurus({
    this.id = '',
    required this.nama,
    required this.alamat,
    this.noHp,
    required this.jenisUsaha,
    required this.perizinan,
    this.fotoUrl,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'alamat': alamat,
        'noHp': noHp,
        'jenisUsaha': jenisUsaha,
        'perizinan': perizinan,
        'fotoUrl': fotoUrl ?? '',
      };

  static Pengurus fromJson(Map<String, dynamic> json) {
    final rawFoto = json['fotoUrl']?.toString().trim();
    return Pengurus(
      id: json['id'] ?? '',
      nama: json['nama'] ?? '',
      alamat: json['alamat'] ?? '',
      noHp: json['noHp'] != null ? json['noHp'].toString() : null,
      jenisUsaha: json['jenisUsaha'] ?? '',
      perizinan: json['perizinan'] ?? '',
      fotoUrl: (rawFoto != null && rawFoto.isNotEmpty) ? rawFoto : null,
    );
  }
}

class AdminProfile {
  final String nama;
  final String ranting;
  final String email;
  final String alamat;
  final String telepon;

  const AdminProfile({
    this.nama = 'IWAPI',
    this.ranting = 'Ranting Beji',
    this.email = '',
    this.alamat = 'Beji, Kota Depok, Jawa Barat',
    this.telepon = '087880624699',
  });

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'ranting': ranting,
        'email': email,
        'alamat': alamat,
        'telepon': telepon,
      };

  factory AdminProfile.fromJson(
    Map<String, dynamic>? json, {
    String fallbackEmail = '',
  }) {
    if (json == null) {
      return AdminProfile(email: fallbackEmail);
    }
    String readOrDefault(String key, String fallback) {
      final value = json[key]?.toString().trim() ?? '';
      return value.isEmpty ? fallback : value;
    }

    return AdminProfile(
      nama: readOrDefault('nama', 'IWAPI'),
      ranting: readOrDefault('ranting', 'Ranting Beji'),
      email: readOrDefault('email', fallbackEmail),
      alamat: readOrDefault('alamat', 'Beji, Kota Depok, Jawa Barat'),
      telepon: readOrDefault('telepon', '087880624699'),
    );
  }
}
