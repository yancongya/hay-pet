plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Distribution credentials are injected for the build process only.
// Incomplete or missing credentials may never fall back to Android's debug key.
val releaseSigningValues = listOf(
    "HAYPET_ANDROID_KEYSTORE",
    "HAYPET_ANDROID_STORE_PASSWORD",
    "HAYPET_ANDROID_KEY_ALIAS",
    "HAYPET_ANDROID_KEY_PASSWORD",
).associateWith { providers.environmentVariable(it).orNull }
val releaseSigningReady = releaseSigningValues.values.all { !it.isNullOrBlank() }
val releaseStore = releaseSigningValues["HAYPET_ANDROID_KEYSTORE"]?.let { file(it).canonicalFile }
val repositoryRoot = rootProject.projectDir.parentFile.parentFile.canonicalFile

android {
    namespace = "io.github.yancongya.heypet"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "io.github.yancongya.heypet"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "app_name", "HeyPet")
    }

    signingConfigs {
        create("production") {
            if (releaseSigningReady) {
                storeFile = releaseStore
                storePassword = releaseSigningValues["HAYPET_ANDROID_STORE_PASSWORD"]
                keyAlias = releaseSigningValues["HAYPET_ANDROID_KEY_ALIAS"]
                keyPassword = releaseSigningValues["HAYPET_ANDROID_KEY_PASSWORD"]
                storeType = "PKCS12"
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "HeyPet DEV")
        }
        release {
            signingConfig = signingConfigs.getByName("production")
        }
        configureEach {
            if (name == "profile") {
                applicationIdSuffix = ".profile"
                resValue("string", "app_name", "HeyPet Profile")
            }
        }
    }
}

val verifyReleaseSigning by tasks.registering {
    group = "verification"
    description = "Fail closed when distribution signing is missing or stored inside the repository."
    doLast {
        check(releaseSigningReady) {
            "Release signing is not configured. Use the protected signing build entry; debug keys are forbidden."
        }
        check(releaseStore != null && releaseStore.isFile && !releaseStore.toPath().startsWith(repositoryRoot.toPath())) {
            "Release keystore must be a real file outside this repository."
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyReleaseSigning)
}

flutter {
    source = "../.."
}
