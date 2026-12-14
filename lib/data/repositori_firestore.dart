import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/akun.dart';
import '../models/aturan_pesanan.dart';
import '../models/pelanggan.dart';
import '../models/pesanan.dart';
import '../models/profil_usaha.dart';
import '../models/riwayat_perubahan.dart';
import 'repositori.dart';

/// Penyimpanan di Cloud Firestore sesuai pemetaan Tabel 3.7:
/// - koleksi `pelanggan` (field nama);
/// - koleksi `pesanan` (struktur Tabel 3.8), dengan rincian menu,
///   ongkos kirim, dan pembayaran sebagai array berisi map;
/// - subkoleksi `riwayat` di bawah setiap dokumen pesanan.
///
/// Agar aplikasi dapat dipakai lebih dari satu pemilik, seluruh koleksi
/// itu diletakkan di bawah dokumen `usaha/{uid}` milik akun yang sedang
/// masuk. Dokumen `usaha/{uid}` sendiri menyimpan profil usaha. Aturan
/// keamanan Firestore hanya mengizinkan akun membaca dan menulis
/// dokumen usahanya sendiri.
class RepositoriFirestore implements Repositori {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User get _pengguna {
    final pengguna = FirebaseAuth.instance.currentUser;
    if (pengguna == null) throw StateError('Belum ada akun yang masuk.');
    return pengguna;
  }

  String get _email => Undangan.rapikanEmail(_pengguna.email ?? '');

  /// Dokumen usaha yang diikuti akun yang sedang masuk: usahanya sendiri
  /// (pemilik) atau usaha pemilik yang mengundangnya (karyawan).
  DocumentReference<Map<String, dynamic>> get _usaha {
    final usahaId = Akun.aktif.value.usahaId;
    return _db
        .collection('usaha')
        .doc(usahaId.isNotEmpty ? usahaId : _pengguna.uid);
  }

  DocumentReference<Map<String, dynamic>> get _akun =>
      _db.collection('akun').doc(_pengguna.uid);

  // ── Akun dan peran ───────────────────────────────────────────

  @override
  Future<Akun?> bacaAkun() async {
    final snap = await _akun.get();
    final data = snap.data();
    if (data == null) return null;
    final akun = Akun(
      usahaId: (data['usahaId'] as String?) ?? _pengguna.uid,
      peran: Peran.dariNama(data['peran'] as String?),
      superAdmin: await cekSuperAdmin(),
    );
    if (akun.karyawan) {
      // Karyawan yang sudah dikeluarkan pemilik tidak lagi terhubung.
      final anggota = await _db
          .collection('usaha')
          .doc(akun.usahaId)
          .collection('anggota')
          .doc(_pengguna.uid)
          .get();
      if (!anggota.exists) {
        await _akun.delete();
        return null;
      }
    }
    return akun;
  }

  @override
  Future<Undangan?> cariUndangan() async {
    if (_email.isEmpty) return null;
    final snap = await _db.collection('undangan').doc(_email).get();
    final data = snap.data();
    return data == null ? null : Undangan.fromMap(snap.id, data);
  }

  @override
  Future<Akun> terimaUndangan(Undangan undangan) async {
    await _pengguna.reload();
    final pengguna = FirebaseAuth.instance.currentUser!;
    if (!pengguna.emailVerified) throw const EmailBelumDiverifikasi();
    final usaha = _db.collection('usaha').doc(undangan.usahaId);
    final batch = _db.batch();
    batch.set(usaha.collection('anggota').doc(pengguna.uid), {
      ...Anggota(uid: pengguna.uid, email: _email, peran: Peran.karyawan)
          .toMap(),
      'bergabung': FieldValue.serverTimestamp(),
    });
    batch.set(_akun, {
      'usahaId': undangan.usahaId,
      'peran': Peran.karyawan.name,
    });
    batch.delete(_db.collection('undangan').doc(_email));
    await batch.commit();
    return Akun(
      usahaId: undangan.usahaId,
      peran: Peran.karyawan,
      superAdmin: await cekSuperAdmin(),
    );
  }

  @override
  Future<Akun> daftarSebagaiPemilik() async {
    final uid = _pengguna.uid;
    await _akun.set({'usahaId': uid, 'peran': Peran.pemilik.name});
    return Akun(
      usahaId: uid,
      peran: Peran.pemilik,
      superAdmin: await cekSuperAdmin(),
    );
  }

  @override
  Future<bool> cekSuperAdmin() async {
    try {
      final snap = await _db.collection('admin').doc(_pengguna.uid).get();
      return snap.exists;
    } on FirebaseException {
      return false;
    }
  }

  @override
  Stream<List<Anggota>> pantauAnggota() => _usaha
      .collection('anggota')
      .snapshots()
      .map((s) => [for (final d in s.docs) Anggota.fromMap(d.id, d.data())]);

  @override
  Stream<List<Undangan>> pantauUndanganUsaha() => _db
      .collection('undangan')
      .where('usahaId', isEqualTo: _usaha.id)
      .snapshots()
      .map((s) => [for (final d in s.docs) Undangan.fromMap(d.id, d.data())]);

  // Lapisan layanan memeriksa peran sebelum menulis ke Firestore; Security
  // Rules memeriksa lagi di sisi server.

  @override
  Future<void> undangKaryawan(String email, String namaUsaha) async {
    OperasiDitolak.pastikan(
      Akun.aktif.value.bolehKelolaKaryawan,
      'Hanya pemilik yang boleh mengelola karyawan.',
    );
    final e = Undangan.rapikanEmail(email);
    await _db
        .collection('undangan')
        .doc(e)
        .set(
          Undangan(email: e, usahaId: _usaha.id, namaUsaha: namaUsaha).toMap(),
        );
  }

  @override
  Future<void> batalkanUndangan(String email) async {
    OperasiDitolak.pastikan(
      Akun.aktif.value.bolehKelolaKaryawan,
      'Hanya pemilik yang boleh mengelola karyawan.',
    );
    await _db
        .collection('undangan')
        .doc(Undangan.rapikanEmail(email))
        .delete();
  }

  @override
  Future<void> keluarkanAnggota(String uid) async {
    OperasiDitolak.pastikan(
      Akun.aktif.value.bolehKelolaKaryawan,
      'Hanya pemilik yang boleh mengelola karyawan.',
    );
    await _usaha.collection('anggota').doc(uid).delete();
  }

  @override
  Stream<List<RingkasanUsaha>> pantauSemuaUsaha() =>
      _db.collection('usaha').snapshots().map(
            (s) => [
              for (final d in s.docs) RingkasanUsaha.fromMap(d.id, d.data()),
            ]..sort((a, b) => a.nama.compareTo(b.nama)),
          );

  @override
  Future<void> aturAktifUsaha(String usahaId, bool aktif) async {
    OperasiDitolak.pastikan(
      Akun.aktif.value.superAdmin,
      'Hanya Super Admin yang boleh mengubah status usaha.',
    );
    await _db.collection('usaha').doc(usahaId).update({'aktif': aktif});
  }

  CollectionReference<Map<String, dynamic>> get _pelanggan =>
      _usaha.collection('pelanggan');
  CollectionReference<Map<String, dynamic>> get _pesanan =>
      _usaha.collection('pesanan');

  // ── Profil usaha ─────────────────────────────────────────────

  @override
  Stream<ProfilUsaha?> pantauProfil() => _usaha.snapshots().map((d) {
    final data = d.data();
    return data == null ? null : ProfilUsaha.fromMap(data);
  });

  @override
  Future<void> simpanProfil(ProfilUsaha profil) => _usaha.set({
    ...profil.toMap(),
    'diperbarui': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  // ── Pelanggan ────────────────────────────────────────────────

  @override
  Stream<List<Pelanggan>> pantauPelanggan() => _pelanggan
      .orderBy('nama')
      .snapshots()
      .map((s) => [for (final d in s.docs) Pelanggan.fromMap(d.id, d.data())]);

  @override
  Future<Pelanggan> simpanPelanggan(Pelanggan pelanggan) async {
    if (pelanggan.id.isEmpty) {
      final ref = await _pelanggan.add(pelanggan.toMap());
      return pelanggan.copyWith(id: ref.id);
    }
    await _pelanggan.doc(pelanggan.id).update(pelanggan.toMap());
    return pelanggan;
  }

  // ── Pesanan ──────────────────────────────────────────────────

  /// pelangganId disimpan sebagai reference ke koleksi pelanggan.
  Map<String, Object?> _keDokumen(Pesanan pesanan) {
    final data = pesanan.toMap();
    data['pelangganId'] = pesanan.pelangganId.isEmpty
        ? null
        : _pelanggan.doc(pesanan.pelangganId);
    return data;
  }

  Pesanan _dariDokumen(String id, Map<String, dynamic> data) {
    final salinan = Map<String, Object?>.from(data);
    final ref = salinan['pelangganId'];
    if (ref is DocumentReference) salinan['pelangganId'] = ref.id;
    return Pesanan.fromMap(id, salinan);
  }

  @override
  Stream<List<Pesanan>> pantauPesanan() => _pesanan
      .orderBy('tanggalNota', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) _dariDokumen(d.id, d.data())]);

  @override
  Stream<Pesanan?> pantauSatuPesanan(String id) =>
      _pesanan.doc(id).snapshots().map((d) {
        final data = d.data();
        return data == null ? null : _dariDokumen(d.id, data);
      });

  @override
  Stream<List<RiwayatPerubahan>> pantauRiwayat(String pesananId) => _pesanan
      .doc(pesananId)
      .collection('riwayat')
      .orderBy('waktu', descending: true)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) RiwayatPerubahan.fromMap(d.id, d.data()),
        ],
      );

  @override
  Future<String> tambahPesanan(Pesanan pesanan) async {
    final sekarang = DateTime.now();
    final ref = await _pesanan.add(
      _keDokumen(pesanan.copyWith(dibuatPada: sekarang, diubahPada: sekarang)),
    );
    return ref.id;
  }

  @override
  Future<void> ubahPesanan(Pesanan lama, Pesanan baru) async {
    final sekarang = DateTime.now();
    final riwayat = AturanPesanan.bandingkan(lama, baru, sekarang);
    if (riwayat.isEmpty) return;

    final ref = _pesanan.doc(lama.id);
    // update() hanya menulis field yang disebut, sehingga field audit
    // dibuatPada tidak tersentuh. Bila dokumen sudah dihapus, update()
    // gagal (not-found) dan perubahan tidak membuat dokumen baru.
    final data = _keDokumen(baru.copyWith(diubahPada: sekarang))
      ..remove('dibuatPada');
    final batch = _db.batch();
    batch.update(ref, data);
    for (final r in riwayat) {
      batch.set(ref.collection('riwayat').doc(), r.toMap());
    }
    await batch.commit();
  }

  @override
  Future<void> hapusPesanan(String id) async {
    OperasiDitolak.pastikan(
      Akun.aktif.value.bolehHapusPesanan,
      'Hanya pemilik yang boleh menghapus pesanan.',
    );
    final ref = _pesanan.doc(id);
    final riwayat = await ref.collection('riwayat').get();
    final batch = _db.batch();
    for (final d in riwayat.docs) {
      batch.delete(d.reference);
    }
    batch.delete(ref);
    await batch.commit();
  }
}
