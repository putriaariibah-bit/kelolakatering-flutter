import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

/// Mengunduh atau membagikan berkas hasil ekspor. Dapat diganti tiruan
/// pada pengujian widget.
typedef UnduhBerkas = Future<void> Function(
  Uint8List data,
  String namaBerkas,
  String mimeType,
);

/// Versi web mengunduh berkasnya; ponsel membuka menu berbagi agar
/// berkas dapat disimpan atau dikirim.
Future<void> unduhBerkas(
  Uint8List data,
  String namaBerkas,
  String mimeType,
) async {
  final berkas = XFile.fromData(data, mimeType: mimeType, name: namaBerkas);
  if (kIsWeb) {
    await berkas.saveTo(namaBerkas);
    return;
  }
  await SharePlus.instance.share(
    ShareParams(files: [berkas], fileNameOverrides: [namaBerkas]),
  );
}
