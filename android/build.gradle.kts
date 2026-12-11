allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// TODO: bật lại EasterEgg và StopShip (xoá khối này và khối lint trong app/build.gradle.kts) khi build bằng JDK 21
// hoặc khi Android Gradle Plugin sửa lỗi. Với AGP 9.3.1 chạy trên JDK 17, CommentDetector của lint gọi
// List.removeLast() (chỉ có từ Java 21) nên lint tự lỗi khi phân tích plugin, làm hỏng bản build release:
// gặp ở image_picker_android 0.8.13+25 (JavaDocParser) và google_maps_flutter_android (Convert.java).
// Chỉ tắt hai check của detector này; các check lint khác vẫn chạy. Đặt trước evaluationDependsOn để kịp cấu hình.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.api.dsl.LibraryExtension> {
            lint { disable += setOf("EasterEgg", "StopShip") }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
