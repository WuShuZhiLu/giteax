import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: read android/key.properties (git-ignored), or the same values
// from environment variables (used by CI). Every release build must use this
// stable key so users can upgrade in place without uninstalling.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

fun signingProp(name: String, env: String): String? =
    (keystoreProperties.getProperty(name) ?: System.getenv(env))?.takeIf { it.isNotBlank() }

val releaseStoreFile: File? = signingProp("storeFile", "GITEAX_KEYSTORE_FILE")?.let {
    val f = File(it)
    if (f.isAbsolute) f else rootProject.file(it)
}
val releaseStorePassword = signingProp("storePassword", "GITEAX_STORE_PASSWORD")
val releaseKeyAlias = signingProp("keyAlias", "GITEAX_KEY_ALIAS")
val releaseKeyPassword = signingProp("keyPassword", "GITEAX_KEY_PASSWORD")
val releaseSigningReady = releaseStoreFile?.isFile == true &&
    releaseStorePassword != null && releaseKeyAlias != null && releaseKeyPassword != null

android {
    namespace = "com.giteax.giteax"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.giteax.giteax"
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
        if (releaseSigningReady) {
            create("release") {
                keyAlias = releaseKeyAlias!!
                keyPassword = releaseKeyPassword!!
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword!!
            }
        }
    }

    buildTypes {
        release {
            if (releaseSigningReady) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

// Never fall back to the debug key for release builds: fail before packaging if
// no release keystore is configured.
tasks.configureEach {
    if (name == "assembleRelease" || name == "bundleRelease" || name == "packageRelease") {
        doFirst {
            if (!releaseSigningReady) {
                throw org.gradle.api.GradleException(
                    "Release signing is not configured. Copy android/key.properties.example to " +
                        "android/key.properties and point storeFile to your release keystore " +
                        "(or set GITEAX_KEYSTORE_FILE, GITEAX_STORE_PASSWORD, GITEAX_KEY_ALIAS and " +
                        "GITEAX_KEY_PASSWORD). Use the same keystore for every release so users can " +
                        "upgrade in place. Never commit the keystore or passwords."
                )
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
