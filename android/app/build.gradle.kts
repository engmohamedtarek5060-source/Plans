import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Load release signing config from android/key.properties if it exists.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists()

if (hasReleaseSigning) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// A release build signed with the debug key can't be uploaded to Play (and
// would install over nothing). Fail loudly instead of producing one silently.
// For a local smoke test of a release build, pass -PallowDebugSigning=true.
val allowDebugSigning =
    (project.findProperty("allowDebugSigning") as String?)?.toBoolean() == true

gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any { task ->
        val name = task.name
        (name.startsWith("assemble") || name.startsWith("bundle")) &&
            name.endsWith("Release")
    }
    if (buildsRelease && !hasReleaseSigning && !allowDebugSigning) {
        throw GradleException(
            "Release build requested but android/key.properties is missing. " +
                "Add the release keystore (see docs) or pass " +
                "-PallowDebugSigning=true for a local, non-distributable build."
        )
    }
}

android {
    namespace = "cloud.plansksa.app"

    // Must be at least the target API (see targetSdk below).
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // The app's identity on Google Play. It can never change after the
        // first upload: a different id is a different app on the store.
        applicationId = "cloud.plansksa.app"

        minSdk = flutter.minSdkVersion
        // Google Play: since 31 Aug 2026, new apps and updates must target
        // Android 16 (API 36) or higher. Never drop below it, whatever the
        // Flutter default is.
        targetSdk = maxOf(flutter.targetSdkVersion, 36)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            // Every key must be present: a missing one would otherwise fail
            // with an unhelpful "null cannot be cast to String".
            fun signingProp(name: String): String =
                (keystoreProperties[name] as String?)?.trim()?.takeIf { it.isNotEmpty() }
                    ?: throw GradleException(
                        "android/key.properties is missing '$name'. It needs " +
                            "storePassword, keyPassword, keyAlias and storeFile."
                    )

            create("release") {
                keyAlias = signingProp("keyAlias")
                keyPassword = signingProp("keyPassword")
                storePassword = signingProp("storePassword")
                storeFile = file(signingProp("storeFile")).also {
                    if (!it.exists()) {
                        throw GradleException(
                            "Keystore not found at ${it.absolutePath} " +
                                "(storeFile in android/key.properties)."
                        )
                    }
                }
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                // Debug signing is NOT suitable for Google Play production.
                signingConfigs.getByName("debug")
            }

            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}