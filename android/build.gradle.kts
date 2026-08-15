import org.gradle.api.tasks.compile.JavaCompile
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

plugins {
    id("com.google.gms.google-services") version "4.4.4" apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

fun Project.ensureAndroidNamespace() {
    val androidExtension = extensions.findByName("android") ?: return

    val getNamespace = androidExtension.javaClass.methods.firstOrNull {
        it.name == "getNamespace" && it.parameterCount == 0
    }
    val setNamespace = androidExtension.javaClass.methods.firstOrNull {
        it.name == "setNamespace" && it.parameterCount == 1
    }

    if (getNamespace == null || setNamespace == null) {
        return
    }

    val existingNamespace = getNamespace.invoke(androidExtension) as? String
    if (!existingNamespace.isNullOrBlank()) {
        return
    }

    val manifest = file("src/main/AndroidManifest.xml")
    if (!manifest.exists()) {
        return
    }

    val manifestText = manifest.readText()
    val packageName = Regex("""package\s*=\s*\"([^\"]+)\"""")
        .find(manifestText)
        ?.groupValues
        ?.getOrNull(1)

    if (!packageName.isNullOrBlank()) {
        setNamespace.invoke(androidExtension, packageName)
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
    pluginManager.withPlugin("com.android.library") {
        ensureAndroidNamespace()
    }
    pluginManager.withPlugin("com.android.application") {
        ensureAndroidNamespace()
    }

    if (name == "pusher_client") {
        tasks.withType<JavaCompile>().configureEach {
            sourceCompatibility = JavaVersion.VERSION_1_8.toString()
            targetCompatibility = JavaVersion.VERSION_1_8.toString()
        }

        tasks.withType<KotlinCompile>().configureEach {
            compilerOptions {
                jvmTarget.set(JvmTarget.JVM_1_8)
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
