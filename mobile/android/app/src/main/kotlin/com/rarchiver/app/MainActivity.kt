package com.rarchiver.app

import io.flutter.embedding.android.FlutterActivity

/**
 * Actividad principal de RArchiver.
 * La interfaz corre sobre Flutter/Impeller y el motor de archivos/compresión
 * se carga directamente como librería nativa Rust (`librarchiver_core.so`).
 */
class MainActivity : FlutterActivity()
