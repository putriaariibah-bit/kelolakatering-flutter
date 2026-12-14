import 'package:flutter/foundation.dart';

/// Peran pengguna di dalam satu usaha (pengembangan lanjutan di luar
/// Bab III, untuk kebutuhan multi role).
///
/// - Pemilik: pembuat usaha; boleh semua, termasuk menghapus pesanan,
///   melihat Rekap, mengubah Profil Usaha, dan mengelola karyawan.
/// - Karyawan: diundang pemilik lewat email; boleh mencatat dan melihat
///   pesanan, membuat nota, dan mencatat pembayaran.
enum Peran {
  pemilik('Pemilik'),
  karyawan('Karyawan');

  const Peran(this.label);
  final String label;

  static Peran dariNama(String? nama) =>
      nama == Peran.karyawan.name ? Peran.karyawan : Peran.pemilik;
}

/// Akun yang sedang masuk: usaha yang diikutinya, perannya di usaha itu,
/// dan apakah ia Super Admin aplikasi.
class Akun {
  /// ID dokumen `usaha/{usahaId}`; sama dengan UID pemilik usaha.
  final String usahaId;
  final Peran peran;

  /// Super Admin aplikasi KelolaKatering: melihat semua usaha dan dapat
  /// menonaktifkannya. Ditetapkan lewat dokumen `admin/{uid}` di Console.
  final bool superAdmin;

  const Akun({
    required this.usahaId,
    required this.peran,
    this.superAdmin = false,
  });

  /// Akun bawaan sebelum gerbang masuk selesai (dan pada pengujian):
  /// pemilik dengan usaha milik akun yang sedang masuk.
  static const Akun bawaan = Akun(usahaId: '', peran: Peran.pemilik);

  /// Akun yang sedang masuk; diisi oleh [GerbangAkun].
  static final ValueNotifier<Akun> aktif = ValueNotifier(bawaan);

  bool get pemilik => peran == Peran.pemilik;
  bool get karyawan => peran == Peran.karyawan;

  bool get bolehHapusPesanan => pemilik;
  bool get bolehLihatRekap => pemilik;
  bool get bolehUbahProfil => pemilik;
  bool get bolehKelolaKaryawan => pemilik;

  Akun copyWith({bool? superAdmin}) => Akun(
        usahaId: usahaId,
        peran: peran,
        superAdmin: superAdmin ?? this.superAdmin,
      );
}

/// Karyawan yang sudah bergabung ke usaha (`usaha/{id}/anggota/{uid}`).
class Anggota {
  final String uid;
  final String email;
  final Peran peran;

  const Anggota({required this.uid, required this.email, required this.peran});

  Map<String, dynamic> toMap() => {'email': email, 'peran': peran.name};

  factory Anggota.fromMap(String uid, Map<String, dynamic> data) => Anggota(
        uid: uid,
        email: (data['email'] as String?) ?? '',
        peran: Peran.dariNama(data['peran'] as String?),
      );
}

/// Undangan pemilik untuk satu email (`undangan/{email}`).
class Undangan {
  final String email;
  final String usahaId;
  final String namaUsaha;

  const Undangan({
    required this.email,
    required this.usahaId,
    required this.namaUsaha,
  });

  /// Email selalu disimpan dalam huruf kecil agar cocok dengan email akun.
  static String rapikanEmail(String email) => email.trim().toLowerCase();

  Map<String, dynamic> toMap() => {
        'usahaId': usahaId,
        'namaUsaha': namaUsaha,
        'peran': Peran.karyawan.name,
      };

  factory Undangan.fromMap(String email, Map<String, dynamic> data) =>
      Undangan(
        email: email,
        usahaId: (data['usahaId'] as String?) ?? '',
        namaUsaha: (data['namaUsaha'] as String?) ?? '',
      );
}

/// Ringkasan satu usaha untuk halaman Super Admin.
class RingkasanUsaha {
  final String id;
  final String nama;
  final String alamat;
  final String whatsapp;
  final bool aktif;

  const RingkasanUsaha({
    required this.id,
    required this.nama,
    required this.alamat,
    required this.whatsapp,
    required this.aktif,
  });

  factory RingkasanUsaha.fromMap(String id, Map<String, dynamic> data) =>
      RingkasanUsaha(
        id: id,
        nama: (data['nama'] as String?) ?? '',
        alamat: (data['alamat'] as String?) ?? '',
        whatsapp: (data['whatsapp'] as String?) ?? '',
        aktif: data['aktif'] != false,
      );
}

/// Operasi ditolak lapisan layanan karena peran akun tidak berhak,
/// misalnya karyawan mencoba menghapus pesanan.
class OperasiDitolak implements Exception {
  final String pesan;

  const OperasiDitolak(this.pesan);

  /// Melempar [OperasiDitolak] bila [boleh] bernilai false.
  static void pastikan(bool boleh, String pesan) {
    if (!boleh) throw OperasiDitolak(pesan);
  }

  @override
  String toString() => pesan;
}

/// Akun karyawan belum memverifikasi email, sehingga belum boleh
/// menerima undangan (Rules mensyaratkan email terverifikasi).
class EmailBelumDiverifikasi implements Exception {
  const EmailBelumDiverifikasi();
}
