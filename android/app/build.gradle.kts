import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val walletCapture = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",")
    .map { String(Base64.getDecoder().decode(it)) }
    .lastOrNull { it.startsWith("WALLET_CAPTURE=") } != "WALLET_CAPTURE=false"

// Keep fictional examples out of profile and release bundles.
val photoDemoAssets = tasks.register<Sync>("stagePhotoDemos") {
    from("../../assets/demo_receipts")
    into(layout.buildDirectory.dir("photoDemoAssets/flutter_assets/assets/demo_receipts"))
}
tasks.matching { it.name == "mergeDebugAssets" }.configureEach {
    dependsOn(photoDemoAssets)
}

android {
    sourceSets.getByName("debug").assets.srcDir(layout.buildDirectory.dir("photoDemoAssets").get().asFile)
    buildFeatures { buildConfig = true }
    namespace = "com.example.smart_expense_ai"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        manifestPlaceholders["walletEnabled"] = walletCapture.toString()
        buildConfigField("boolean", "WALLET_CAPTURE", walletCapture.toString())
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.smart_expense_ai"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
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
