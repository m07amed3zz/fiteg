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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// image_picker_android's release lint crashes on JDK 17 (the same crash the
// local build worked around with -x lintVital*). Lint is not part of the
// deliverable, so switch the vital lint tasks off for every module.
subprojects {
    tasks.configureEach {
        if (name.contains("lintVital")) {
            enabled = false
        }
    }
}
