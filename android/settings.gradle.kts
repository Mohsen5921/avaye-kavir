pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        // Google-hosted mirror of Maven Central; place before Maven Central.
        maven {
            name = "GoogleMavenCentralMirrorEU"
            url = uri("https://maven-central-eu.storage-download.googleapis.com/maven2/")
        }
        google()
        gradlePluginPortal()
        mavenCentral()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

dependencyResolutionManagement {
    repositories {
        // Also mirror regular Android/project dependencies.
        maven {
            name = "GoogleMavenCentralMirrorEU"
            url = uri("https://maven-central-eu.storage-download.googleapis.com/maven2/")
        }
        google()
        mavenCentral()
    }
}

include(":app")
