buildscript {
    if (file("google-services.json").isFile) {
        repositories { google(); mavenCentral() }
        dependencies { classpath("com.google.gms:google-services:4.4.4") }
    }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val useFirebase = file("google-services.json").isFile
if (useFirebase) apply(plugin = "com.google.gms.google-services")
val includeAuth = useFirebase || providers.gradleProperty("compileCloudLogin").isPresent
dependencies {
    testImplementation("junit:junit:4.13.2")
}
if (includeAuth) {
    dependencies {
        implementation(platform("com.google.firebase:firebase-bom:34.5.0"))
        implementation("com.google.firebase:firebase-auth")
        implementation("androidx.credentials:credentials:1.3.0")
        implementation("androidx.credentials:credentials-play-services-auth:1.3.0")
        implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")
    }
}

android {
    namespace = "dev.ritm"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.ritm"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("beta") {
            storeFile = System.getenv("RITM_KEYSTORE")?.let { file(it) }
            storePassword = System.getenv("RITM_PASS")
            keyAlias = "ritm"
            keyPassword = System.getenv("RITM_PASS")
        }
    }

    buildTypes {
        debug {
            if (providers.gradleProperty("target").orNull?.endsWith("check_release.dart") == true) {
                applicationIdSuffix = ".releasecheck"
            }
            if (providers.gradleProperty("target").orNull?.endsWith("check_accounts.dart") == true) {
                applicationIdSuffix = ".accountcheck"
            }
        }
        release {
            applicationIdSuffix = ".beta"
            signingConfig = signingConfigs.getByName("beta")
        }
    }
}

kotlin {
    sourceSets.getByName("main").kotlin.srcDir(if (includeAuth) "src/online" else "src/offline")
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

