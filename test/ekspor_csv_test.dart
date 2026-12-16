import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kelola_katering/models/pembayaran.dart';
import 'package:kelola_katering/screens/rekap_screen.dart';
import 'package:kelola_katering/utils/ekspor_csv.dart';
import 'package:kelola_katering/utils/theme.dart';

import 'data_uji.dart';

void main() {
  test('CSV hanya memuat pesanan bulan yang dipilih, menurut tanggal nota', () {
    final csv = EksporCsv.pesananBulan([
      pesananUji(nama: 'Oktober', tanggal: DateTime(2026, 10, 31)),
      pesananUji(nama: 'November', tanggal: DateTime(2026, 11, 1)),
    ], 2026, 10);

    final baris = csv.trim().split('\r\n');
    expect(baris, hasLength(2)); // judul kolom + 1 pesanan
    expect(baris[1], contains('Oktober'));
    expect(csv, isNot(contains('November')));
  });

  test('CSV memuat rincian, total, pembayaran, dan status setiap pesanan', () {
    final csv = EksporCsv.pesananBulan([
      pesananUji(nama: 'Bu Rina', tanggal: DateTime(2026, 12, 3)).copyWith(
        pembayaran: [
          Pembayaran(
            noUrut: 1,
            tanggalBayar: DateTime(2026, 12, 3),
            nominal: 50000,
          ),
        ],
      ),
    ], 2026, 12);

    expect(csv.startsWith('﻿'), isTrue, reason: 'BOM agar Excel membaca UTF-8');
    final kolom = csv.trim().split('\r\n')[1].split(';');
    final judul = csv.replaceFirst('﻿', '').split('\r\n')[0].split(';');
    String nilai(String nama) => kolom[judul.indexOf(nama)];

    expect(nilai('Tanggal nota'), '03/12/2026');
    expect(nilai('Pelanggan'), 'Bu Rina');
    expect(nilai('Rincian menu'), contains('Rica ayam 2 x 40000'));
    expect(nilai('Total menu'), '105000');
    expect(nilai('Total ongkos kirim'), '36000');
    expect(nilai('Total tagihan'), '141000');
    expect(nilai('Total dibayar'), '50000');
    expect(nilai('Sisa tagihan'), '91000');
    expect(nilai('Status pembayaran'), 'DP');
  });

  test('Nilai yang memuat titik koma atau tanda kutip diapit tanda kutip', () {
    final csv = EksporCsv.pesananBulan([
      pesananUji(nama: 'Kantor "A"; lantai 2', tanggal: DateTime(2026, 12, 1)),
    ], 2026, 12);
    expect(csv, contains('"Kantor ""A""; lantai 2"'));
  });

  testWidgets('Tombol Unduh data di Rekap mengirim berkas CSV bulan itu',
      (tester) async {
    Uint8List? isi;
    String? nama;
    final sekarang = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RekapScreen(
          semua: [pesananUji(nama: 'Bu Rina', tanggal: sekarang)],
          unduh: (data, namaBerkas, mime) async {
            isi = data;
            nama = namaBerkas;
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('unduh-csv')));
    await tester.pumpAndSettle();

    final bulan = sekarang.month.toString().padLeft(2, '0');
    expect(nama, 'pesanan_${sekarang.year}-$bulan.csv');
    expect(utf8.decode(isi!), contains('Bu Rina'));
    expect(find.textContaining('1 pesanan'), findsWidgets);
  });
}
