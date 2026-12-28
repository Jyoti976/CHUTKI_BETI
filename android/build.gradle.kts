// Keep legacy plugin build scripts on the same Android and Kotlin tooling.
subprojects {
    buildscript.configurations.matching { it.name == "classpath" }.all {
        resolutionStrategy.force("com.android.tools.build:gradle:8.10.1", "org.jetbrains.kotlin:kotlin-gradle-plugin:2.1.0")
    }
}
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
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
