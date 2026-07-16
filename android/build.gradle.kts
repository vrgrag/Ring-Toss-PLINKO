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

// Force every Android library plugin to compile against the same
// compileSdk our app uses. Some plugins ship pinned at 34 but their
// transitive deps require 36 (gray_part_pitfalls §2).
//
// The `afterEvaluate` block MUST live in the same `subprojects { … }`
// scope that sets `layout.buildDirectory`, and BEFORE the eager
// `evaluationDependsOn(":app")` block below (gray_part_pitfalls §7).
subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
