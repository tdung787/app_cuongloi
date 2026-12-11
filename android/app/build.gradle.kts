import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Khoá Google Maps: đọc MAPS_API_KEY trong android/local.properties (không đưa vào git), hoặc biến môi trường
// cùng tên khi build trên máy CI. Thiếu khoá thì app vẫn chạy, màn Bản đồ báo thiếu khoá.
val localProperties = Properties().apply {
    rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}
val mapsApiKey: String = localProperties.getProperty("MAPS_API_KEY") ?: System.getenv("MAPS_API_KEY") ?: ""

// Bản thử nghiệm: build kèm --dart-define=DU_LIEU_GIA=true (xem README.md). Flutter chuyển các dart-define sang
// Gradle trong thuộc tính "dart-defines": mỗi mục KEY=VALUE mã base64, cách nhau dấu phẩy.
val demoBuild: Boolean = (findProperty("dart-defines") as String?)
    ?.split(",")
    ?.any { String(Base64.getDecoder().decode(it)) == "DU_LIEU_GIA=true" } == true

android {
    namespace = "vn.edu.girc.pcttcuongloi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "vn.edu.girc.pcttcuongloi"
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
        manifestPlaceholders["mapsApiKey"] = mapsApiKey
        // Bản thử cài song song với bản thật: mã gói thêm đuôi .demo, tên có chữ "(thử)".
        if (demoBuild) applicationIdSuffix = ".demo"
        manifestPlaceholders["appName"] = if (demoBuild) "PCTT Cường Lợi (thử)" else "PCTT Cường Lợi"
    }

    lint {
        // Xem TODO trong android/build.gradle.kts: CommentDetector lỗi trên JDK 17.
        disable += setOf("EasterEgg", "StopShip")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
