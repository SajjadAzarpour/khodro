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

// Offline build: local-maven-repo holds complete POM+AAR sets for lifecycle
// 2.6.2 but only POMs for the 2.6.1 that fragment 1.7.1 requests transitively.
// Without network Gradle cannot fetch the 2.6.1 AARs, so force those four
// modules to the mirrored 2.6.2 patch release in every module (including the
// vendored video_player_android, whose own classpath app-level constraints do
// not cover).
subprojects {
    configurations.all {
        resolutionStrategy {
            force(
                "androidx.lifecycle:lifecycle-livedata:2.6.2",
                "androidx.lifecycle:lifecycle-livedata-core:2.6.2",
                "androidx.lifecycle:lifecycle-viewmodel:2.6.2",
                "androidx.lifecycle:lifecycle-viewmodel-savedstate:2.6.2",
            )
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
