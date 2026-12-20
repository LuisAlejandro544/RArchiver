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
      expect(isArchiveFileName('respaldo.rar'), isTrue);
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
      expect(formatExtension(rust.ArchiveFormat.rar), '.rar');
    });

    test('excluye RAR de los formatos permitidos para compresión', () {
      expect(compressibleArchiveFormats, isNot(contains(rust.ArchiveFormat.rar)));
      expect(compressibleArchiveFormats, contains(rust.ArchiveFormat.zip));
      expect(compressibleArchiveFormats, contains(rust.ArchiveFormat.sevenZ));
    });
  });

  group('formatItemCount', () {
    test('usa singular, plural y texto genérico correctamente', () {
      expect(formatItemCount(null), 'Carpeta');
      expect(formatItemCount(0), '0 elementos');
      expect(formatItemCount(1), '1 elemento');
      expect(formatItemCount(24), '24 elementos');
    });
  });

  group('isTextFileName', () {
    test('detecta archivos de texto, configuración y código', () {
      expect(isTextFileName('notas.txt'), isTrue);
      expect(isTextFileName('README.md'), isTrue);
      expect(isTextFileName('config.json'), isTrue);
      expect(isTextFileName('main.rs'), isTrue);
      expect(isTextFileName('Dockerfile'), isTrue);
      expect(isTextFileName('.gitignore'), isTrue);
    });

    test('descarta binarios y multimedia', () {
      expect(isTextFileName('foto.png'), isFalse);
      expect(isTextFileName('video.mp4'), isFalse);
      expect(isTextFileName('respaldo.zip'), isFalse);
    });
  });

  group('archiveBaseName', () {
    test('elimina extensiones dobles y simples correctamente', () {
      expect(archiveBaseName('/tmp/respaldo.tar.gz'), 'respaldo');
      expect(archiveBaseName('/tmp/logs.tar.xz'), 'logs');
      expect(archiveBaseName('/tmp/datos.tar.zst'), 'datos');
      expect(archiveBaseName('/tmp/copia.TAR.BZ2'), 'copia');
      expect(archiveBaseName('/tmp/paquete.tgz'), 'paquete');
      expect(archiveBaseName('/tmp/fotos.zip'), 'fotos');
      expect(archiveBaseName('/tmp/respaldo.RAR'), 'respaldo');
      expect(archiveBaseName('/tmp/app.v1.2.7z'), 'app.v1.2');
    });
  });

  group('isAlreadyExistsError', () {
    test('detecta mensajes de conflicto de Rust en español e inglés', () {
      expect(
        isAlreadyExistsError('El archivo o carpeta ya existe: /tmp/a.txt'),
        isTrue,
      );
      expect(isAlreadyExistsError('File already exists'), isTrue);
      expect(isAlreadyExistsError('Permiso denegado'), isFalse);
    });
  });

  group('isImageFileName', () {
    test('detecta formatos de imagen compatibles', () {
      expect(isImageFileName('foto.jpg'), isTrue);
      expect(isImageFileName('captura.JPEG'), isTrue);
      expect(isImageFileName('icono.png'), isTrue);
      expect(isImageFileName('banner.webp'), isTrue);
      expect(isImageFileName('animacion.gif'), isTrue);
      expect(isImageFileName('moderna.avif'), isTrue);
      expect(isImageFileName('mapa.bmp'), isTrue);
    });

    test('descarta archivos que no son imágenes', () {
      expect(isImageFileName('pista.mp3'), isFalse);
      expect(isImageFileName('notas.txt'), isFalse);
      expect(isImageFileName('respaldo.zip'), isFalse);
    });
  });

  group('isAudioFileName', () {
    test('detecta formatos de audio compatibles', () {
      expect(isAudioFileName('cancion.mp3'), isTrue);
      expect(isAudioFileName('efecto.WAV'), isTrue);
      expect(isAudioFileName('master.flac'), isTrue);
      expect(isAudioFileName('voz.ogg'), isTrue);
      expect(isAudioFileName('nota.m4a'), isTrue);
      expect(isAudioFileName('stream.aac'), isTrue);
      expect(isAudioFileName('mensaje.opus'), isTrue);
    });

    test('descarta archivos que no son audio', () {
      expect(isAudioFileName('foto.png'), isFalse);
      expect(isAudioFileName('notas.txt'), isFalse);
      expect(isAudioFileName('respaldo.zip'), isFalse);
    });
  });

  group('formatDuration', () {
    test('formatea segundos, minutos, horas y valores negativos', () {
      expect(formatDuration(Duration.zero), '0:00');
      expect(formatDuration(const Duration(seconds: 9)), '0:09');
      expect(formatDuration(const Duration(minutes: 3, seconds: 5)), '3:05');
      expect(
        formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
      expect(formatDuration(const Duration(seconds: -12)), '0:00');
    });
  });

  group('classifyDirectoryError', () {
    test('detecta acceso denegado en español e inglés', () {
      expect(
        classifyDirectoryError('Acceso denegado: /storage/emulated/0/Android/data'),
        DirectoryErrorKind.accessDenied,
      );
      expect(
        classifyDirectoryError('Permission denied (os error 13)'),
        DirectoryErrorKind.accessDenied,
      );
      expect(
        directoryErrorTitle(DirectoryErrorKind.accessDenied),
        'Acceso denegado',
      );
    });

    test('detecta carpeta corrupta o ilegible y errores de E/S', () {
      expect(
        classifyDirectoryError('Carpeta corrupta o ilegible: /sdcard/rota'),
        DirectoryErrorKind.corrupted,
      );
      expect(
        classifyDirectoryError('Input/output error (os error 5)'),
        DirectoryErrorKind.corrupted,
      );
      expect(
        classifyDirectoryError('Not a directory (os error 20)'),
        DirectoryErrorKind.corrupted,
      );
      expect(
        directoryErrorTitle(DirectoryErrorKind.corrupted),
        'Carpeta corrupta o ilegible',
      );
    });

    test('clasifica carpeta inexistente y errores genéricos', () {
      expect(
        classifyDirectoryError('La ruta no existe: /tmp/fantasma'),
        DirectoryErrorKind.notFound,
      );
      expect(
        classifyDirectoryError('Fallo desconocido'),
        DirectoryErrorKind.generic,
      );
    });
  });

  group('progreso y cancelación', () {
    test('formatea velocidad de transferencia en B/s, KB/s, MB/s y GB/s', () {
      expect(formatTransferSpeed(0), '0 B/s');
      expect(formatTransferSpeed(500), '500 B/s');
      expect(formatTransferSpeed(2048), '2.00 KB/s');
      expect(formatTransferSpeed(15 * 1024 * 1024), '15.0 MB/s');
    });

    test('calcula ETA legible a partir de bytes pendientes y velocidad', () {
      expect(formatEta(0, 1024), 'Calculando...');
      expect(formatEta(1024, 0), 'Calculando...');
      expect(formatEta(5000, 1000), '5 s');
      expect(formatEta(125 * 1024, 1024), '2m 05s');
    });

    test('detecta errores de cancelación en español e inglés', () {
      expect(isCancelledError('Operación cancelada por el usuario'), isTrue);
      expect(isCancelledError('Task cancelled'), isTrue);
      expect(isCancelledError('Permiso denegado'), isFalse);
    });
  });

  group('video, markdown y apk', () {
    test('reconoce extensiones de video, markdown y apk', () {
      expect(isVideoFileName('clip.mp4'), isTrue);
      expect(isVideoFileName('pelicula.MKV'), isTrue);
      expect(isVideoFileName('foto.jpg'), isFalse);

      expect(isMarkdownFileName('README.md'), isTrue);
      expect(isMarkdownFileName('guia.MARKDOWN'), isTrue);
      expect(isMarkdownFileName('nota.txt'), isFalse);

      expect(isApkFileName('RArchiver-arm64-v8a-release.apk'), isTrue);
      expect(isApkFileName('respaldo.zip'), isFalse);
    });

    test('extrae ABIs, conteo de DEX y firma de entradas APK', () {
      final entries = [
        rust.ArchiveEntry(
          name: 'classes.dex',
          path: 'classes.dex',
          isDir: false,
          uncompressedSize: BigInt.from(1000),
          compressedSize: BigInt.from(500),
          encrypted: false,
        ),
        rust.ArchiveEntry(
          name: 'classes2.dex',
          path: 'classes2.dex',
          isDir: false,
          uncompressedSize: BigInt.from(900),
          compressedSize: BigInt.from(450),
          encrypted: false,
        ),
        rust.ArchiveEntry(
          name: 'librarchiver_core.so',
          path: 'lib/arm64-v8a/librarchiver_core.so',
          isDir: false,
          uncompressedSize: BigInt.from(2000),
          compressedSize: BigInt.from(1000),
          encrypted: false,
        ),
        rust.ArchiveEntry(
          name: 'librarchiver_core.so',
          path: 'lib/armeabi-v7a/librarchiver_core.so',
          isDir: false,
          uncompressedSize: BigInt.from(1800),
          compressedSize: BigInt.from(900),
          encrypted: false,
        ),
        rust.ArchiveEntry(
          name: 'resources.arsc',
          path: 'resources.arsc',
          isDir: false,
          uncompressedSize: BigInt.from(300),
          compressedSize: BigInt.from(300),
          encrypted: false,
        ),
        rust.ArchiveEntry(
          name: 'CERT.RSA',
          path: 'META-INF/CERT.RSA',
          isDir: false,
          uncompressedSize: BigInt.from(400),
          compressedSize: BigInt.from(300),
          encrypted: false,
        ),
      ];

      final stats = extractApkArchiveStats(entries);
      expect(stats.dexCount, 2);
      expect(stats.abis, ['arm64-v8a', 'armeabi-v7a']);
      expect(stats.hasResourcesArsc, isTrue);
      expect(stats.hasSignature, isTrue);
      expect(stats.fileCount, 6);
    });
  });
}
