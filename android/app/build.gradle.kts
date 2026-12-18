import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.dsl.KotlinVersion

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// 【顶层新增，不在android{}内部】适配AGP9.1.1 + Kotlin2.4.10新DSL
kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
        languageVersion.set(KotlinVersion.KOTLIN_2_4)
        apiVersion.set(KotlinVersion.KOTLIN_2_4)
    }
}

val localPropertiesFile = rootProject.file("local.properties")
val localProperties = Properties().apply {
    if (localPropertiesFile.exists()) {
        localPropertiesFile.inputStream().use { load(it) }
    }
}

val mStoreFile: File = file(System.getenv("XBONE_KEYSTORE_FILE") ?: "keystore.jks")
// 口令优先读 local.properties（本地构建），读不到再读环境变量（CI 从 Secrets 注入）。
val mStorePassword: String? = localProperties.getProperty("storePassword")
    ?: System.getenv("XBONE_KEYSTORE_PASSWORD")
val mKeyAlias: String? = localProperties.getProperty("keyAlias")
    ?: System.getenv("XBONE_KEY_ALIAS")
val mKeyPassword: String? = localProperties.getProperty("keyPassword")
    ?: System.getenv("XBONE_KEY_PASSWORD")
val isRelease = mStoreFile.exists()
        && mStorePassword != null
        && mKeyAlias != null
        && mKeyPassword != null

android {
    namespace = "com.follow.clash"
    compileSdk = 36
    ndkVersion = "27.3.13750724"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // ====== 已删除旧的 kotlinOptions {} 废弃代码 ======

    defaultConfig {
        applicationId = "com.follow.clash"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // APK 体积优化：把 .so 压进 APK（安装时解压），能省约 40MB 下载体积。
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    signingConfigs {
        if (isRelease) {
            create("release") {
                storeFile = mStoreFile
                storePassword = mStorePassword
                keyAlias = mKeyAlias
                keyPassword = mKeyPassword
            }
        }
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
            applicationIdSuffix = ".debug"
        }

        release {
            isMinifyEnabled = false
            isShrinkResources = false
            isDebuggable = false

            // 有正式密钥库（android/app/keystore.jks + local.properties 里的三项口令）时用 release 签名，
            // 保证每次 CI 出的包签名一致、能覆盖升级；没有时退回 debug 签名，避免本地/他人构建直接失败。
            signingConfig = if (isRelease) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(project(":core"))
    implementation("androidx.core:core-splashscreen:1.0.1")
    implementation("com.google.code.gson:gson:2.10.1")
    implementation("com.android.tools.smali:smali-dexlib2:3.0.9") {
        exclude(group = "com.google.guava", module = "guava")
    }
}
