import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kelola_katering/data/repositori.dart';
import 'package:kelola_katering/data/repositori_memori.dart';
import 'package:kelola_katering/models/akun.dart';
import 'package:kelola_katering/models/profil_usaha.dart';
import 'package:kelola_katering/screens/admin_screen.dart';
import 'package:kelola_katering/screens/cek_status_login.dart';
import 'package:kelola_katering/screens/detail_pesanan_screen.dart';
import 'package:kelola_katering/screens/karyawan_screen.dart';
import 'package:kelola_katering/screens/profil_usaha_screen.dart';
import 'package:kelola_katering/utils/theme.dart';

import 'data_uji.dart';

Widget _bungkus(Widget anak) => MaterialApp(theme: AppTheme.light, home: anak);

const _undanganSari = Undangan(
  email: 'karyawan@contoh.com',
  usahaId: 'usaha-sari',
  namaUsaha: 'Dapur Bu Sari',
);

void main() {
  late RepositoriMemori repo;

  setUp(() {
    repo = RepositoriMemori(email: 'karyawan@contoh.com');
    Repositori.instance = repo;
  });
  tearDown(() {
    Akun.aktif.value = Akun.bawaan;
    ProfilUsaha.aktif.value = ProfilUsaha.kosong;
  });

  testWidgets('Akun baru tanpa undangan menjadi pemilik usahanya sendiri',
      (tester) async {
    await tester.pumpWidget(_bungkus(const GerbangAkun()));
    await tester.pumpAndSettle();

    expect(Akun.aktif.value.pemilik, isTrue);
    expect(Akun.aktif.value.usahaId, repo.uid);
    expect(find.byType(ProfilUsahaScreen), findsOneWidget);
  });

  testWidgets('Akun yang diundang bergabung sebagai karyawan tanpa Rekap',
      (tester) async {
    repo.undangan[_undanganSari.email] = _undanganSari;
    await tester.pumpWidget(_bungkus(const GerbangAkun()));
    await tester.pumpAndSettle();

    expect(find.byType(UndanganScreen), findsOneWidget);
    expect(find.textContaining('Dapur Bu Sari'), findsOneWidget);

    await tester.tap(find.byKey(const Key('terima-undangan')));
    await tester.pumpAndSettle();

    expect(Akun.aktif.value.karyawan, isTrue);
    expect(Akun.aktif.value.usahaId, 'usaha-sari');
    expect(repo.undangan, isEmpty);
    // Karyawan tidak diminta mengisi profil dan tidak melihat Rekap.
    expect(find.byType(ProfilUsahaScreen), findsNothing);
    expect(find.byKey(const Key('nav-rekap')), findsNothing);
    expect(find.byKey(const Key('nav-profil-usaha')), findsNothing);
  });

  testWidgets('Undangan ditolak bila email belum diverifikasi',
      (tester) async {
    repo.emailTerverifikasi = false;
    repo.undangan[_undanganSari.email] = _undanganSari;
    await tester.pumpWidget(_bungkus(const GerbangAkun()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('terima-undangan')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('perlu-verifikasi')), findsOneWidget);
    expect(Akun.aktif.value.karyawan, isFalse);
  });

  testWidgets('Usaha yang dinonaktifkan tidak dapat dibuka', (tester) async {
    repo.akun = const Akun(usahaId: 'uid-uji', peran: Peran.pemilik);
    await repo.simpanProfil(
      const ProfilUsaha(nama: 'Dapur Bu Sari', usahaAktif: false),
    );
    await tester.pumpWidget(_bungkus(const GerbangAkun()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('usaha-nonaktif')), findsOneWidget);
  });

  testWidgets('Karyawan tidak melihat tombol Hapus Pesanan', (tester) async {
    Akun.aktif.value = const Akun(usahaId: 'u', peran: Peran.karyawan);
    final id = await repo.tambahPesanan(pesananUji());
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_bungkus(
      DetailPesananScreen(pesanan: pesananUji().copyWith(id: id)),
    ));
    await tester.pump();

    expect(find.byKey(const Key('hapus-pesanan')), findsNothing);
    expect(find.byKey(const Key('lihat-nota')), findsOneWidget);
  });

  testWidgets('Profil pemilik membuka Kelola Karyawan; admin melihat panel',
      (tester) async {
    Akun.aktif.value =
        const Akun(usahaId: 'u', peran: Peran.pemilik, superAdmin: true);
    await tester.pumpWidget(_bungkus(const ProfilUsahaScreen(
      awal: ProfilUsaha(nama: 'Dapur Bu Sari'),
      punyaKataSandi: true,
    )));

    expect(find.byKey(const Key('kelola-karyawan')), findsOneWidget);
    expect(find.byKey(const Key('panel-super-admin')), findsOneWidget);
  });

  testWidgets('Pemilik mengundang karyawan lewat email', (tester) async {
    await tester.pumpWidget(_bungkus(
      const KaryawanScreen(emailPemilik: 'pemilik@contoh.com'),
    ));

    await tester.enterText(
        find.byKey(const Key('email-karyawan')), 'pemilik@contoh.com');
    await tester.tap(find.byKey(const Key('kirim-undangan')));
    await tester.pump();
    expect(find.text('Tidak bisa mengundang email sendiri'), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('email-karyawan')), ' Andi@Contoh.com ');
    await tester.tap(find.byKey(const Key('kirim-undangan')));
    await tester.pumpAndSettle();

    expect(repo.undangan.keys, ['andi@contoh.com']);
    expect(find.text('andi@contoh.com'), findsOneWidget);
  });

  test('Lapisan layanan menolak karyawan menghapus pesanan', () async {
    final id = await repo.tambahPesanan(pesananUji());
    Akun.aktif.value = const Akun(usahaId: 'u', peran: Peran.karyawan);

    await expectLater(repo.hapusPesanan(id), throwsA(isA<OperasiDitolak>()));
    await expectLater(
      repo.undangKaryawan('a@contoh.com', 'Usaha'),
      throwsA(isA<OperasiDitolak>()),
    );
    expect(await repo.pantauPesanan().first, hasLength(1));
  });

  test('Lapisan layanan menolak pemilik biasa mengubah status usaha', () async {
    await expectLater(
      repo.aturAktifUsaha('a', false),
      throwsA(isA<OperasiDitolak>()),
    );
  });

  testWidgets('Super Admin menonaktifkan usaha lain setelah konfirmasi',
      (tester) async {
    Akun.aktif.value =
        const Akun(usahaId: 'a', peran: Peran.pemilik, superAdmin: true);
    repo.semuaUsaha['a'] = const RingkasanUsaha(
        id: 'a', nama: 'Mustika Ayu Catering', alamat: '', whatsapp: '',
        aktif: true);
    repo.semuaUsaha['b'] = const RingkasanUsaha(
        id: 'b', nama: 'Dapur Bu Sari', alamat: '', whatsapp: '',
        aktif: true);
    await tester.pumpWidget(_bungkus(const AdminScreen(usahaSendiri: 'a')));
    await tester.pump();

    expect(find.text('2 usaha terdaftar · 2 aktif'), findsOneWidget);
    // Usaha milik admin sendiri tidak bisa dinonaktifkan.
    expect(tester.widget<Switch>(find.byKey(const Key('aktif-a'))).onChanged,
        isNull);

    await tester.tap(find.byKey(const Key('aktif-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('konfirmasi-nonaktif')));
    await tester.pumpAndSettle();

    expect(repo.semuaUsaha['b']!.aktif, isFalse);
    expect(find.text('2 usaha terdaftar · 1 aktif'), findsOneWidget);
  });
}
