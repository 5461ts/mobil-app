import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Google Play yükleme anahtarı (upload key). android/key.properties dosyasından okunur:
//   storePassword=...
//   keyPassword=...
//   keyAlias=upload
//   storeFile=upload-keystore.jks   (android/app/ klasörüne göre)
// Dosya yoksa (ör. kendi telefonunuza kurulacak APK derlemesi) debug anahtarıyla imzalanır.
// GitHub derlemesi bu dosyayı depo Secrets'larından oluşturur (.github/workflows/build-aab.yml).
// key.properties ve .jks dosyaları .gitignore'dadır; ASLA depoya eklemeyin.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val yayinAnahtariVar = keystorePropertiesFile.exists()
if (yayinAnahtariVar) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.degerim.degerim"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Mağazadaki kalıcı uygulama kimliği. Play'e ilk yüklemeden sonra DEĞİŞTİRİLEMEZ.
        applicationId = "com.degerim.degerim"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // pubspec.yaml'daki "version: 1.0.0+1" → versionName 1.0.0, versionCode 1
        // (GitHub derlemelerinde --build-number ile her derlemede artırılır).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (yayinAnahtariVar) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (yayinAnahtariVar) {
                signingConfigs.getByName("release")
            } else {
                // Yalnızca kendi cihazınıza kurulum için; Play Store bu imzayı kabul etmez.
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
