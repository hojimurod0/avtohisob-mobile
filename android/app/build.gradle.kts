import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase push: Firebase konsolidan olingan google-services.json shu papkaga (android/app) qo'yilsa yoqiladi.
// Fayl bo'lmasa ilova push'siz yig'iladi va ishlaydi.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release imzo kaliti: android/key.properties (git'ga kirmaydi).
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val hasReleaseKey = keystoreProperties.getProperty("storeFile") != null

// Release yig'ma jim "noto'g'ri" chiqmasin (server-oldi audit A4, A5):
//  - API_BASE_URL berilmasa ilova DEMO bo'lib qoladi (ma'lumot faqat telefonda) → xato;
//  - key.properties bo'lmasa debug kalit bilan imzolanadi (keyingi yangilanish ustidan o'rnatilmaydi) → xato.
// Ataylab demo / debug imzoli APK kerak bo'lsa: AVTOHISOB_ALLOW_DEMO=1 / AVTOHISOB_ALLOW_DEBUG_SIGNING=1
// (yoki `--android-project-arg=allowDemo=true` / `allowDebugSigning=true`).
fun allowed(prop: String, env: String) =
    (project.findProperty(prop)?.toString() == "true") || System.getenv(env) == "1"

val isReleaseBuild = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
if (isReleaseBuild) {
    val dartDefines = (project.findProperty("dart-defines")?.toString() ?: "")
        .split(",")
        .filter { it.isNotBlank() }
        .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
    val apiBaseUrl = dartDefines.firstOrNull { it.startsWith("API_BASE_URL=") }?.substringAfter("=")?.trim() ?: ""
    if (apiBaseUrl.isEmpty() && !allowed("allowDemo", "AVTOHISOB_ALLOW_DEMO")) {
        throw GradleException(
            "API_BASE_URL berilmagan - release yig'ma DEMO bo'lib qoladi. env/prod.json ga server manzilini yozing va " +
                "--dart-define-from-file=env/prod.json bilan yig'ing (ataylab demo: AVTOHISOB_ALLOW_DEMO=1).",
        )
    }
    if (apiBaseUrl.isNotEmpty() && !apiBaseUrl.startsWith("https://")) {
        throw GradleException("API_BASE_URL https:// bilan boshlanishi kerak (hozir: $apiBaseUrl).")
    }
    if (!hasReleaseKey && !allowed("allowDebugSigning", "AVTOHISOB_ALLOW_DEBUG_SIGNING")) {
        throw GradleException(
            "android/key.properties yo'q - release APK debug kalit bilan imzolanardi va keyingi yangilanish ustidan " +
                "o'rnatilmasdi. Kalitni joyiga qo'ying (README, 'Imzolash kaliti'); ataylab: AVTOHISOB_ALLOW_DEBUG_SIGNING=1.",
        )
    }
}

android {
    namespace = "uz.avtohisob.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications uchun (rejalashtirilgan eslatmalar).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "uz.avtohisob.mobile"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
