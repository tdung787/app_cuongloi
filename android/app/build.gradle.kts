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

// Khoá ký bản phát hành: android/key.properties (cách tạo: docs/phat-hanh.md). storeFile là đường dẫn tuyệt đối, hoặc
// tính từ thư mục android/. Thiếu hay sai thì build release dừng và báo lỗi, không tự ký bằng khoá debug.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties().apply {
    keyPropertiesFile.takeIf { it.exists() }?.reader()?.use { load(it) }
}
val signingProblem: String? = if (!keyPropertiesFile.exists()) {
    "Thiếu tệp android/key.properties."
} else {
    val missing = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .filter { keyProperties.getProperty(it).isNullOrBlank() }
    when {
        missing.isNotEmpty() -> "Tệp android/key.properties thiếu: ${missing.joinToString()}."
        !rootProject.file(keyProperties.getProperty("storeFile")).exists() ->
            "Không có keystore ${rootProject.file(keyProperties.getProperty("storeFile"))} (storeFile trong android/key.properties)."
        else -> null
    }
}
// Chỉ để cài thử, phải ghi rõ khi build: flutter build apk … -P ky-debug=true. Không dùng được cho .aab.
val debugSigned: Boolean = findProperty("ky-debug") == "true"

gradle.taskGraph.whenReady {
    val bundle = hasTask("${project.path}:bundleRelease")
    if (!bundle && !hasTask("${project.path}:packageRelease")) return@whenReady
    if (debugSigned) {
        if (bundle) throw GradleException("Bản .aab cho CH Play không được ký bằng khoá debug: bỏ -P ky-debug=true.")
        logger.quiet("CẢNH BÁO: bản release này ký bằng khoá debug, chỉ để cài thử, không phát hành.")
    } else if (signingProblem != null) {
        throw GradleException("Không ký được bản phát hành. $signingProblem Xem docs/phat-hanh.md, mục Khoá ký.")
    }
}

android {
    namespace = "vn.edu.girc.pcttcuongloi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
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

    signingConfigs {
        if (signingProblem == null) {
            create("release") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // null khi thiếu khoá: taskGraph.whenReady ở trên đã dừng build trước khi đóng gói.
            signingConfig = if (debugSigned) signingConfigs.getByName("debug") else signingConfigs.findByName("release")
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
