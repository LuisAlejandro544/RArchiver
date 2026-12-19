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
    compileSdk = 36
    ndkVersion = "27.0.12077973"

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

        ndk {
            // Soporte explícito solo para móviles ARM de 32 y 64 bits (sin PC x86/x86_64).
            abiFilters += listOf("armeabi-v7a", "arm64-v8a")
        }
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
