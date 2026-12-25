import java.util.Base64
import java.net.URI

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val flutterDefines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",")
    .map { String(Base64.getDecoder().decode(it)) }
val walletCapture = flutterDefines
    .lastOrNull { it.startsWith("WALLET_CAPTURE=") } != "WALLET_CAPTURE=false"

// Supply credentials through the release environment, never through Dart defines.
val uploadStore = providers.environmentVariable("FINFLOUSSI_STORE_FILE").orNull
val uploadPassword = providers.environmentVariable("FINFLOUSSI_STORE_PASSWORD").orNull
val uploadAlias = providers.environmentVariable("FINFLOUSSI_KEY_ALIAS").orNull
val keySecret = providers.environmentVariable("FINFLOUSSI_KEY_PASSWORD").orNull
val releaseId = providers.environmentVariable("FINFLOUSSI_APPLICATION_ID").orNull
val validateRelease = tasks.register("checkFinFloussiRelease") {
    doLast {
        check(releaseId != null && releaseId.matches(Regex("[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+")) &&
            !releaseId.startsWith("com.example.")) {
            "Set FINFLOUSSI_APPLICATION_ID to your permanent application ID. See docs/release.md."
        }
        check(!uploadStore.isNullOrBlank() && file(uploadStore).isFile &&
            !uploadStore.endsWith("debug.keystore", ignoreCase = true) &&
            !uploadPassword.isNullOrBlank() && !uploadAlias.isNullOrBlank() &&
            !uploadAlias.equals("androiddebugkey", ignoreCase = true) && !keySecret.isNullOrBlank()) {
            "Release signing requires a dedicated upload key. See docs/release.md."
        }
        check(flutterDefines.none { it.startsWith("LAN_CERT=") || it.startsWith("OPENAI_API_KEY=") }) {
            "Remove LAN certificates and server credentials from release defines."
        }
        val address = flutterDefines.lastOrNull { it.startsWith("COACH_URL=") }?.substringAfter('=')
        if (!address.isNullOrBlank()) {
            val uri = runCatching { URI(address) }.getOrNull()
            check(uri != null && uri.scheme == "https" && !uri.host.isNullOrEmpty() &&
                uri.userInfo == null && uri.query == null && uri.fragment == null &&
                uri.path == "/coach" && uri.host !in setOf("localhost","127.0.0.1","[::1]")) {
                "COACH_URL must be https://your-host/coach or omitted for offline use."
            }
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach { dependsOn(validateRelease) }

// Keep fictional examples out of profile and release bundles.
val photoDemoAssets = tasks.register<Sync>("stagePhotoDemos") {
    from("../../assets/demo_receipts")
    into(layout.buildDirectory.dir("photoDemoAssets/flutter_assets/assets/demo_receipts"))
}
tasks.matching { it.name == "mergeDebugAssets" }.configureEach {
    dependsOn(photoDemoAssets)
}

android {
    if (!walletCapture) {
        sourceSets.getByName("release").manifest.srcFile("src/noWallet/AndroidManifest.xml")
    }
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

    signingConfigs {
        create("release") {
            storeFile = uploadStore?.let { file(it) }
            storePassword = uploadPassword
            keyAlias = uploadAlias
            keyPassword = keySecret
        }
    }
    buildTypes {
        debug {
            if (providers.gradleProperty("finfloussiPreview").orNull == "true") {
                applicationIdSuffix = ".preview"
            }
        }
        release {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles("proguard-rules.pro")
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        if (releaseId != null) variant.applicationId.set(releaseId)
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
