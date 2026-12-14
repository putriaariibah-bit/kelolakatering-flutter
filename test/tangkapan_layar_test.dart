// Membuat tangkapan layar README ke docs/screenshots/.
//
// Tidak ikut berjalan pada `flutter test` biasa. Jalankan dengan:
//   flutter test --run-skipped test/tangkapan_layar_test.dart
//
// Data yang tampil adalah data contoh (bukan data usaha sungguhan).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kelola_katering/data/repositori.dart';
import 'package:kelola_katering/data/repositori_memori.dart';
import 'package:kelola_katering/main.dart';
import 'package:kelola_katering/models/akun.dart';
import 'package:kelola_katering/models/ongkos_kirim.dart';
import 'package:kelola_katering/models/pembayaran.dart';
import 'package:kelola_katering/models/pesanan.dart';
import 'package:kelola_katering/models/profil_usaha.dart';
import 'package:kelola_katering/models/rincian_menu.dart';
import 'package:kelola_katering/screens/admin_screen.dart';
import 'package:kelola_katering/screens/karyawan_screen.dart';
import 'package:kelola_katering/screens/masuk_screen.dart';
import 'package:kelola_katering/screens/nota_screen.dart';
import 'package:kelola_katering/screens/profil_usaha_screen.dart';
import 'package:kelola_katering/widgets/sidebar_menu.dart';

const _ponsel = Size(375, 812);
const _web = Size(1280, 800);

const _profilContoh = ProfilUsaha(
  nama: 'Dapur Contoh',
  alamat: 'Jl. Contoh No. 1, Semarang',
  whatsapp: '081200000000',
);

Future<void> _muatHuruf() async {
  final inter = FontLoader('Inter');
  for (final berat in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$berat.ttf'));
  }
  await inter.load();

  final ikon = _berkasIkonMaterial();
  if (ikon != null) {
    final bytes = ikon.readAsBytesSync();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

/// Font ikon Material ada di cache Flutter SDK, tidak di folder proyek.
File? _berkasIkonMaterial() {
  const bagian = 'artifacts/material_fonts/MaterialIcons-Regular.otf';
  final akar = Platform.environment['FLUTTER_ROOT'];
  if (akar != null) {
    final f = File('$akar/bin/cache/$bagian');
    if (f.existsSync()) return f;
  }
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    for (final calon in ['${dir.path}/$bagian', '${dir.path}/cache/$bagian']) {
      final f = File(calon);
      if (f.existsSync()) return f;
    }
    dir = dir.parent;
  }
  return null;
}

Pesanan _pesanan(
  String nama,
  int hariLalu, {
  required List<(String, int, int)> menu,
  int dibayar = 0,
  int kirim = 1,
}) {
  final hariIni = DateTime.now();
  final t = DateTime(hariIni.year, hariIni.month, hariIni.day)
      .subtract(Duration(days: hariLalu));
  var no = 0;
  return Pesanan(
    pelangganId: nama,
    namaPelanggan: nama,
    tanggalNota: t,
    jenisPesanan: JenisPesanan.sekaligus,
    rincian: [
      for (final (namaMenu, porsi, harga) in menu)
        RincianMenu(
          noUrut: ++no,
          tanggalKirim: t,
          namaMenu: namaMenu,
          jumlahPorsi: porsi,
          hargaPerPorsi: harga,
        ),
    ],
    ongkosKirim: [OngkosKirim(noUrut: 1, jumlahKirim: kirim, tarif: 10000)],
    pembayaran: [
      if (dibayar > 0) Pembayaran(noUrut: 1, tanggalBayar: t, nominal: dibayar),
    ],
  );
}

final _contoh = [
  _pesanan('Bu Rina', 0, menu: [('Nasi ayam bakar', 30, 25000)], dibayar: 760000),
  _pesanan('Kantor Kelurahan', 0,
      menu: [('Nasi box rendang', 50, 30000), ('Es teh', 50, 5000)],
      dibayar: 800000),
  _pesanan('Pak Hendra', 2, menu: [('Tumpeng mini', 10, 45000)]),
  _pesanan('SD Harapan', 4,
      menu: [('Snack box', 120, 8000)], dibayar: 970000),
  _pesanan('Bu Wati', 6,
      menu: [('Rica ayam', 4, 40000), ('Sayur asem', 2, 25000)]),
];

Future<RepositoriMemori> _siapkanData() async {
  final repo = RepositoriMemori();
  Repositori.instance = repo;
  for (final p in _contoh) {
    await repo.tambahPesanan(p);
  }
  ProfilUsaha.aktif.value = _profilContoh;
  return repo;
}

void _aturLayar(WidgetTester tester, Size ukuran, {double rasio = 2}) {
  tester.view.physicalSize = ukuran * rasio;
  tester.view.devicePixelRatio = rasio;
  addTearDown(tester.view.reset);
}

Future<void> _simpan(String nama) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../docs/screenshots/$nama.png'),
  );
}

Future<void> _bukaTab(WidgetTester tester, String label, {bool web = false}) async {
  final wadah = web ? find.byType(SidebarMenu) : find.byType(NavigationBar);
  await tester.tap(find.descendant(of: wadah, matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    autoUpdateGoldenFiles = true;
    await _muatHuruf();
  });

  setUp(() => debugDisableShadows = false);
  tearDown(() {
    debugDisableShadows = true;
    Akun.aktif.value = Akun.bawaan;
    ProfilUsaha.aktif.value = ProfilUsaha.kosong;
  });

  group('Tangkapan layar README',
      skip: 'jalankan dengan --run-skipped', () {
    testWidgets('Masuk (ponsel)', (tester) async {
      _aturLayar(tester, _ponsel);
      await tester.pumpWidget(const KelolaKateringApp(halamanAwal: MasukScreen()));
      await tester.pumpAndSettle();
      await _simpan('01-masuk-ponsel');
      debugDisableShadows = true;
    });

    testWidgets('Pemilik di ponsel', (tester) async {
      await _siapkanData();
      Akun.aktif.value = const Akun(usahaId: 'uid-uji', peran: Peran.pemilik);
      _aturLayar(tester, _ponsel);
      await tester.pumpWidget(const KelolaKateringApp(halamanAwal: HomeShell()));
      await tester.pumpAndSettle();
      await _simpan('02-dashboard-ponsel');

      await _bukaTab(tester, 'Daftar Pesanan');
      await _simpan('03-daftar-pesanan-ponsel');
      debugDisableShadows = true;
    });

    testWidgets('Nota (ponsel)', (tester) async {
      _aturLayar(tester, _ponsel);
      ProfilUsaha.aktif.value = _profilContoh;
      await tester.pumpWidget(
        KelolaKateringApp(halamanAwal: NotaScreen(pesanan: _contoh[1])),
      );
      await tester.pumpAndSettle();
      await _simpan('04-nota-ponsel');
      debugDisableShadows = true;
    });

    testWidgets('Pemilik di web', (tester) async {
      await _siapkanData();
      Akun.aktif.value = const Akun(usahaId: 'uid-uji', peran: Peran.pemilik);
      _aturLayar(tester, _web, rasio: 1);
      await tester.pumpWidget(const KelolaKateringApp(halamanAwal: HomeShell()));
      await tester.pumpAndSettle();
      await _simpan('05-dashboard-web');

      await _bukaTab(tester, 'Rekap', web: true);
      await _simpan('06-rekap-web');
      debugDisableShadows = true;
    });

    testWidgets('Karyawan di web (tanpa Rekap)', (tester) async {
      await _siapkanData();
      Akun.aktif.value = const Akun(usahaId: 'uid-uji', peran: Peran.karyawan);
      _aturLayar(tester, _web, rasio: 1);
      await tester.pumpWidget(const KelolaKateringApp(halamanAwal: HomeShell()));
      await tester.pumpAndSettle();
      await _bukaTab(tester, 'Daftar Pesanan', web: true);
      await _simpan('07-karyawan-web');
      debugDisableShadows = true;
    });

    testWidgets('Panel Super Admin (ponsel)', (tester) async {
      final repo = await _siapkanData();
      Akun.aktif.value =
          const Akun(usahaId: 'a', peran: Peran.pemilik, superAdmin: true);
      repo.semuaUsaha
        ..['a'] = const RingkasanUsaha(
            id: 'a', nama: 'Dapur Contoh', alamat: 'Semarang',
            whatsapp: '', aktif: true)
        ..['b'] = const RingkasanUsaha(
            id: 'b', nama: 'Katering Sehat', alamat: 'Kendal',
            whatsapp: '', aktif: true)
        ..['c'] = const RingkasanUsaha(
            id: 'c', nama: 'Nasi Box Bu Ani', alamat: 'Demak',
            whatsapp: '', aktif: false);
      _aturLayar(tester, _ponsel);
      await tester.pumpWidget(
        const KelolaKateringApp(halamanAwal: AdminScreen(usahaSendiri: 'a')),
      );
      await tester.pumpAndSettle();
      await _simpan('08-panel-super-admin');
      debugDisableShadows = true;
    });
    testWidgets('Profil Usaha (ponsel)', (tester) async {
      await _siapkanData();
      Akun.aktif.value =
          const Akun(usahaId: 'uid-uji', peran: Peran.pemilik, superAdmin: true);
      _aturLayar(tester, const Size(375, 1100));
      await tester.pumpWidget(
        const KelolaKateringApp(
          halamanAwal: ProfilUsahaScreen(
            awal: _profilContoh,
            punyaKataSandi: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _simpan('10-profil-usaha-ponsel');
      debugDisableShadows = true;
    });

    testWidgets('Kelola Karyawan (ponsel)', (tester) async {
      final repo = await _siapkanData();
      Akun.aktif.value = const Akun(usahaId: 'uid-uji', peran: Peran.pemilik);
      repo.anggota['k1'] = const Anggota(
          uid: 'k1', email: 'sari.karyawan@contoh.com', peran: Peran.karyawan);
      repo.undangan['dewi@contoh.com'] = const Undangan(
          email: 'dewi@contoh.com', usahaId: 'uid-uji',
          namaUsaha: 'Dapur Contoh');
      _aturLayar(tester, _ponsel);
      await tester.pumpWidget(
        const KelolaKateringApp(
          halamanAwal: KaryawanScreen(emailPemilik: 'pemilik@contoh.com'),
        ),
      );
      await tester.pumpAndSettle();
      await _simpan('11-kelola-karyawan-ponsel');
      debugDisableShadows = true;
    });
  });
}
