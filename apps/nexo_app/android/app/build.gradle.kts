plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.nexo.nexo_app"

    // 37, while targetSdk stays at 36. These are different knobs and the
    // difference matters here: compileSdk decides which APIs can be *compiled*
    // against, targetSdk decides which runtime behaviour changes the app opts
    // in to. flutter_secure_storage requires its dependents to compile against
    // 37; opting in to Android 17's ACCESS_LOCAL_NETWORK enforcement is a
    // separate decision we are deliberately not making yet (see targetSdk).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.nexo.nexo_app"

        // 26 rather than Flutter's default of 24: it costs about 0.5% of device
        // reach and removes the pre-Oreo notification-channel branch, which the
        // foreground service would otherwise have to carry forever.
        minSdk = 26

        // PINNED, not `flutter.targetSdkVersion`.
        //
        // At targetSdk 37 Android 17 gates every operation Nexo performs behind
        // ACCESS_LOCAL_NETWORK — outgoing TCP, inbound accept, UDP, multicast,
        // .local resolution, NsdManager, raw sockets — and the failure modes are
        // a silent TCP timeout and a bare EPERM, neither of which looks like a
        // permission problem. Play requires only 36 as of 2026-08-31.
        //
        // Moving this to 37 is a deliberate piece of work (runtime permission
        // request, new failure copy, re-test on hardware), not a version bump.
        // See ADR-007 and the Android platform architecture doc §9.
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
