import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The upload key Google Play takes app bundles signed with (android/key.properties, kept out of git, and the key file
// outside the repository). Only `flutter build appbundle` uses it: the APK installed by hand stays signed with the
// debug key, so it still installs over the app already on the phone, whose plays and settings an uninstall would lose
val uploadKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val forPlay = gradle.startParameter.taskNames.any { it.contains("bundle", ignoreCase = true) }

// The AdMob app the free plan's ads come from (config.json ADMOB_APP_ID, beside the Supabase settings). Without one
// Google's test app is used, which serves only test ads
val admobAppId = rootProject.file("../config.json").let { file ->
    val found = if (file.exists()) Regex(""""ADMOB_APP_ID"\s*:\s*"([^"]+)"""").find(file.readText()) else null
    found?.groupValues?.get(1) ?: "ca-app-pub-3940256099942544~3347511713"
}

android {
    namespace = "com.songlog.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.songlog.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    signingConfigs {
        create("upload") {
            if (!uploadKey.isEmpty) {
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
                storeFile = file(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            proguardFiles("proguard-rules.pro")
            signingConfig = if (forPlay) {
                check(!uploadKey.isEmpty) { "android/key.properties is missing: Play takes bundles signed with the upload key" }
                signingConfigs.getByName("upload")
            } else {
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

dependencies {
    // MusicAppsTest.kt checks the video title rules on the computer against the cases the desktop app's tests share
    // (tests/video_titles.json), reading them with the real org.json, as Android's is only a stub there
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
