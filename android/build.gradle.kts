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
subprojects {
    project.evaluationDependsOn(":app")
}

// TODO: bật lại lint cho image_picker_android khi nâng plugin hoặc Android Gradle Plugin.
// image_picker_android 0.8.13+25: lint của AGP tự lỗi (NoSuchMethodError trong JavaDocParser) khi phân tích plugin
// này, làm hỏng bản build release. Lỗi nằm ở bộ đọc mã của lint, không phải một check cụ thể, nên chỉ tắt
// các tác vụ lint của riêng plugin này; lint của app và các plugin khác vẫn chạy.
subprojects {
    if (name == "image_picker_android") {
        tasks.matching { it.name.startsWith("lint") }.configureEach { enabled = false }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
