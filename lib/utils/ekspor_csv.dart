import '../models/pesanan.dart';
import 'format.dart';

/// Ekspor pesanan satu bulan ke CSV untuk diolah di Excel.
///
/// Pesanan dipilih menurut tanggal nota, sama seperti rekap bulanan.
/// Pemisah kolom titik koma dan berkas diawali BOM, supaya Excel
/// berbahasa Indonesia langsung membaginya ke kolom dengan benar.
class EksporCsv {
  static const String _pemisah = ';';

  static const List<String> judulKolom = [
    'No',
    'Tanggal nota',
    'Pelanggan',
    'Jenis pesanan',
    'Rincian menu',
    'Jumlah baris menu',
    'Total menu',
    'Rincian ongkos kirim',
    'Total ongkos kirim',
    'Total tagihan',
    'Rincian pembayaran',
    'Total dibayar',
    'Sisa tagihan',
    'Status pembayaran',
    'Dicatat pada',
    'Terakhir diubah',
    'ID pesanan',
  ];

  static String namaBerkas(int tahun, int bulan) =>
      'pesanan_$tahun-${bulan.toString().padLeft(2, '0')}.csv';

  /// Pesanan bulan [tahun]-[bulan], urut menurut tanggal nota.
  static List<Pesanan> pilih(List<Pesanan> semua, int tahun, int bulan) => [
        for (final p in semua)
          if (p.tanggalNota.year == tahun && p.tanggalNota.month == bulan) p,
      ]..sort((a, b) {
          final t = a.tanggalNota.compareTo(b.tanggalNota);
          if (t != 0) return t;
          final da = a.dibuatPada, db = b.dibuatPada;
          if (da == null || db == null) return 0;
          return da.compareTo(db);
        });

  static String pesananBulan(List<Pesanan> semua, int tahun, int bulan) {
    final teks = StringBuffer('﻿')..write(_baris(judulKolom));
    var no = 0;
    for (final p in pilih(semua, tahun, bulan)) {
      no++;
      teks.write(_baris([
        '$no',
        Format.tanggalAngka(p.tanggalNota),
        p.namaPelanggan,
        p.jenisPesanan.label,
        [
          for (final r in p.rincian)
            '${Format.tanggalAngka(r.tanggalKirim)} ${r.namaMenu} '
                '${r.jumlahPorsi} x ${r.hargaPerPorsi}',
        ].join(' | '),
        '${p.rincian.length}',
        '${p.totalMenu}',
        [
          for (final o in p.ongkosKirim)
            '${o.keterangan.isEmpty ? '' : '${o.keterangan} '}'
                '${o.jumlahKirim} x ${o.tarif}',
        ].join(' | '),
        '${p.totalOngkir}',
        '${p.totalTagihan}',
        [
          for (final b in p.pembayaran)
            '${Format.tanggalAngka(b.tanggalBayar)} ${b.nominal}'
                '${b.keterangan.isEmpty ? '' : ' ${b.keterangan}'}',
        ].join(' | '),
        '${p.totalDibayar}',
        '${p.sisaTagihan}',
        p.statusPembayaran.label,
        _waktu(p.dibuatPada),
        _waktu(p.diubahPada),
        p.id,
      ]));
    }
    return teks.toString();
  }

  static String _waktu(DateTime? t) {
    if (t == null) return '';
    String dua(int n) => n.toString().padLeft(2, '0');
    return '${Format.tanggalAngka(t)} ${dua(t.hour)}:${dua(t.minute)}';
  }

  static String _baris(List<String> nilai) =>
      '${nilai.map(_aman).join(_pemisah)}\r\n';

  static String _aman(String nilai) {
    if (nilai.contains(_pemisah) ||
        nilai.contains('"') ||
        nilai.contains('\n') ||
        nilai.contains('\r')) {
      return '"${nilai.replaceAll('"', '""')}"';
    }
    return nilai;
  }
}
