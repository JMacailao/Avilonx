// AvilonX member app (Flutter). Same application ID and signing key as the old
// web-wrapper app, so phones update in place. Built by .github/workflows/android.yml.
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from the environment (GitHub secrets), never from the repository.
val keystorePath: String? = System.getenv("AVILONX_KEYSTORE")
val keystorePassword: String? = System.getenv("AVILONX_KEYSTORE_PASSWORD")
// The app version lives in /android-app.json (the website reads it for the Update button).
val appInfo = rootProject.file("../../android-app.json").readText()
fun appField(name: String): String =
    Regex("\"$name\"\\s*:\\s*\"?([^\",}]+)").find(appInfo)!!.groupValues[1].trim()

android {
    namespace = "site.avilonx.app"
    // 37: needed by flutter_local_notifications (phones on older Android still install the app).
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "site.avilonx.server"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = appField("versionCode").toInt()
        versionName = appField("versionName")
    }

    signingConfigs {
        create("release") {
            if (keystorePath != null) {
                storeFile = file(keystorePath)
                storePassword = keystorePassword
                keyAlias = "avilonx"
                keyPassword = keystorePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePath != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// AppCompat theme for the fingerprint / face dialog (local_auth) on older Android.
dependencies {
    implementation("androidx.appcompat:appcompat:1.7.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // Recommended with desugaring (avoids a Flutter crash on Android 12L and later).
    implementation("androidx.window:window:1.0.0")
    implementation("androidx.window:window-java:1.0.0")
}
