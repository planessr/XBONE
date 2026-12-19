allprojects {
    repositories {
        // 镜像优先，CI 上偶发 Maven Central 429
        maven("https://maven.aliyun.com/repository/google")
        maven("https://maven.aliyun.com/repository/central")
        maven("https://maven.aliyun.com/repository/public")
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
    tasks.withType<JavaCompile>().configureEach {
        sourceCompatibility = JavaVersion.VERSION_17.toString()
        targetCompatibility = JavaVersion.VERSION_17.toString()
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

// 部分第三方插件（如 dynamic_color 1.7.0）把 compileSdk 写死为 31，会在
// checkReleaseAarMetadata 阶段失败；该问题由 CI 在 pub get 之后统一补丁其 android/build.gradle，
// 把写死的 compileSdkVersion 31 抬到 36，这里不再用反射覆盖各子项目。

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
