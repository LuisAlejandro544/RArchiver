/// Pruebas unitarias de los formateadores y utilidades de RArchiver en Dart.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

void main() {
  group('formatBytes', () {
    test('formatea bytes, KB, MB y GB correctamente', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1.00 KB');
      expect(formatBytes(5 * 1024 * 1024), '5.00 MB');
      expect(formatBytes(2 * 1024 * 1024 * 1024), '2.00 GB');
    });
  });

  group('isArchiveFileName', () {
    test('reconoce formatos simples y dobles', () {
      expect(isArchiveFileName('respaldo.zip'), isTrue);
      expect(isArchiveFileName('juego.7z'), isTrue);
      expect(isArchiveFileName('codigo.tar.gz'), isTrue);
      expect(isArchiveFileName('datos.tar.zst'), isTrue);
      expect(isArchiveFileName('paquete.apk'), isTrue);
    });

    test('descarta archivos no comprimidos', () {
      expect(isArchiveFileName('foto.jpg'), isFalse);
      expect(isArchiveFileName('notas.txt'), isFalse);
      expect(isArchiveFileName('video.mp4'), isFalse);
    });
  });

  group('formatExtension', () {
    test('devuelve extensiones coherentes para todos los formatos', () {
      expect(formatExtension(rust.ArchiveFormat.zip), '.zip');
      expect(formatExtension(rust.ArchiveFormat.sevenZ), '.7z');
      expect(formatExtension(rust.ArchiveFormat.tarGz), '.tar.gz');
      expect(formatExtension(rust.ArchiveFormat.tarBz2), '.tar.bz2');
      expect(formatExtension(rust.ArchiveFormat.tarXz), '.tar.xz');
      expect(formatExtension(rust.ArchiveFormat.tarZst), '.tar.zst');
    });
  });
}
