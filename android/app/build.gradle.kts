import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Gene - Dec, 23, 2026: load optional release signing from android/key.properties or env vars
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val releaseStoreFilePath = keystoreProperties.getProperty("storeFile")
    ?: System.getenv("VAYA_KEYSTORE_PATH")
val releaseStorePassword = keystoreProperties.getProperty("storePassword")
    ?: System.getenv("VAYA_KEYSTORE_PASSWORD")
val releaseKeyAlias = keystoreProperties.getProperty("keyAlias")
    ?: System.getenv("VAYA_KEY_ALIAS")
val releaseKeyPassword = keystoreProperties.getProperty("keyPassword")
    ?: System.getenv("VAYA_KEY_PASSWORD")
// Gene - Dec, 25, 2026: fail release builds on CI or partial signing input instead of silently falling back to debug
val hasAnyReleaseSigningInput = keystorePropertiesFile.exists() ||
    !releaseStoreFilePath.isNullOrBlank() ||
    !releaseStorePassword.isNullOrBlank() ||
    !releaseKeyAlias.isNullOrBlank() ||
    !releaseKeyPassword.isNullOrBlank()
val allowDebugFallbackOnCi = System.getenv("VAYA_ALLOW_DEBUG_SIGNING") == "1"
val requireReleaseSigning =
    (System.getenv("CI") == "true" && !allowDebugFallbackOnCi) ||
    System.getenv("VAYA_REQUIRE_RELEASE_SIGNING") == "true" ||
    hasAnyReleaseSigningInput

val hasReleaseSigning = !releaseStoreFilePath.isNullOrBlank() &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank() &&
    !releaseKeyPassword.isNullOrBlank() &&
    file(releaseStoreFilePath).exists()

if (requireReleaseSigning && !hasReleaseSigning) {
    val requestedTasks = gradle.startParameter.taskNames.joinToString(" ").lowercase()
    if (requestedTasks.contains("release") || requestedTasks.contains("bundle")) {
        throw GradleException(
            "Release signing is required or partially configured, but keystore properties/file are missing. " +
                "Set android/key.properties or VAYA_KEYSTORE_PATH, VAYA_KEYSTORE_PASSWORD, VAYA_KEY_ALIAS, and VAYA_KEY_PASSWORD."
        )
    }
}
/*
val hasReleaseSigning = !releaseStoreFilePath.isNullOrBlank() &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank() &&
    !releaseKeyPassword.isNullOrBlank() &&
    file(releaseStoreFilePath).exists()
*/

android {
    namespace = "com.vaya.vaya"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.vaya.vaya"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Gene - Dec, 20, 2026: bump minSdk to 26 for tracelet_android
        // minSdk = flutter.minSdkVersion
        minSdk = maxOf(flutter.minSdkVersion, 26)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Gene - Dec, 23, 2026: enable R8 minify/shrink and optional release signing config
    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFilePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    /*
    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    */
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
