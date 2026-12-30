plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Direct Gradle builds must never fall back to Flutter's 1.0+1 defaults.
val releaseVersion = rootProject.file("../pubspec.yaml").readLines()
    .single { it.startsWith("version: ") }.removePrefix("version: ").trim().split('+')
require(releaseVersion.size == 2 && releaseVersion[1].toInt() > 2) {
    "Set an unused higher version in pubspec.yaml"
}

android {
    namespace = "ai.chutki.chutki_beti"
    // The trial does not use Vulkan validation layers.
    packaging { jniLibs.excludes.add("**/libVkLayer_khronos_validation.so") }
    compileSdk = 36
    buildToolsVersion = "35.0.0"
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        if (project.findProperty("target-platform") == "android-arm64") {
            ndk { abiFilters.add("arm64-v8a") }
        }
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "ai.chutki.chutki_beti"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 23
        targetSdk = 36
        versionCode = releaseVersion[1].toInt()
        versionName = releaseVersion[0]
    }

    signingConfigs {
        create("trial") {
            storeFile = file(System.getenv("TRIAL_STORE") ?: "missing.jks")
            storePassword = System.getenv("TRIAL_PASSWORD")
            keyAlias = "chutki"
            keyPassword = System.getenv("TRIAL_PASSWORD")
        }
    }
    buildTypes {
        release {
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            signingConfig = signingConfigs.getByName("trial")
        }
    }
}
flutter { source = "../.." }
dependencies { implementation("androidx.documentfile:documentfile:1.0.1"); implementation("androidx.appcompat:appcompat:1.7.0") }
dependencies { implementation(files("libs/sherpa.aar")) }
