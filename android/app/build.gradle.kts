import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.khodro.khodro"
    compileSdk = flutter.compileSdkVersion
    // Pinned to an NDK that is fully installed on this machine. The app has no
    // native code; Flutter only needs the NDK for its own toolchain checks.
    // The SDK's 26.3.11579264 install is incomplete (missing source.properties),
    // which is what flutter.ndkVersion would otherwise select.
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.khodro.khodro"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Release signing keys live in the project root (khodro-release-keystore.jks
        // + khodro-key.properties); both are git-ignored, so debug builds and CI
        // fall back to debug signing when the properties file is absent.
        create("release") {
            // Flutter's Gradle root is the android/ dir; the keystore and its
            // credentials live one level up, in the project root.
            val flutterRoot = rootProject.projectDir.parentFile
            val propsFile = File(flutterRoot, "khodro-key.properties")
            if (propsFile.exists()) {
                val props = Properties()
                propsFile.inputStream().use { stream -> props.load(stream) }
                storeFile = File(flutterRoot, props.getProperty("store-file"))
                storePassword = props.getProperty("store-password")
                keyAlias = props.getProperty("key-alias")
                keyPassword = props.getProperty("key-password")
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".preview"
        }
        release {
            val propsFile = File(rootProject.projectDir.parentFile, "khodro-key.properties")
            signingConfig = if (propsFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

// Cafe Bazaar in-app billing (the premium subscription) over Poolakey, the
// official Bazaar SDK. The artifact is vendored in local-maven-repo/ so this
// offline build environment resolves it; JitPack is the fallback for hosts
// that do not carry the mirror.
repositories {
    maven { url = uri("https://jitpack.io") }
}

dependencies {
    implementation("com.github.cafebazaar.Poolakey:poolakey:2.0.0")
    // Pinned to a version the local mirror serves: Poolakey's POM asks for
    // androidx.fragment 1.4.0, whose own androidx.activity 1.4.0 request is
    // NOT in the mirror, and dl.google.com cannot be reached here. Declaring
    // the higher version wins Gradle's conflict resolution outright.
    implementation("androidx.activity:activity:1.9.2")
}


