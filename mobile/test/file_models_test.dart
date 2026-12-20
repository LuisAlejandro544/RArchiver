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
}
