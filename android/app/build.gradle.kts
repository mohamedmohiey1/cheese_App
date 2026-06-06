import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("com.google.gms.google-services") // FlutterFire
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Load keystore properties
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.example.cheese_app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.example.cheese_app"
        minSdk = flutter.minSdkVersion  // ✅ تعيين minSdk صراحة إلى 21 (مطلوب لـ desugaring)
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
        multiDexEnabled = true  // ✅ تفعيل multidex
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // ✅ إضافة علامة coreLibraryDesugaringEnabled لتفعيل desugaring
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    buildTypes {
        getByName("debug") {
            signingConfig = signingConfigs.getByName("release")   // يمكنك تغيير هذا إذا واجهت مشاكل في debug
        }
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

flutter {
    source = "../.."
}

// ✅ إضافة قسم dependencies (كان مفقوداً)
dependencies {
    // دعم multidex للأجهزة القديمة
    implementation("androidx.multidex:multidex:2.0.1")
    
    // مكتبة desugaring (ضرورية للميزات الحديثة)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}
