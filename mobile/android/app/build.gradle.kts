// Configuración de compilación Android de RArchiver.
// Incluye librerías nativas Rust únicamente para arquitecturas móviles ARM de 32 bits
// (armeabi-v7a) y 64 bits (arm64-v8a), listo para distribución directa APK (Uptodown).
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.rarchiver.app"
    compileSdk = 37
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.rarchiver.app"
        // Android 7.0 (API 24): amplia compatibilidad con teléfonos antiguos de 32 bits.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // No definir ndk.abiFilters aquí porque entra en conflicto con --split-per-abi;
        // las arquitecturas móviles ARM (armeabi-v7a y arm64-v8a) se controlan mediante
        // cargo-ndk y --target-platform=android-arm,android-arm64 en el workflow.
    }

    packaging {
        jniLibs {
            useLegacyPackaging = false
        }
    }

    buildTypes {
        release {
            // Firma debug temporal para que GitHub Actions genere un APK instalable
            // directamente desde el teléfono; cámbiala por tu keystore al publicar.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}
