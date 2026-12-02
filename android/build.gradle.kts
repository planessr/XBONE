allprojects {
    repositories {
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

// 部分第三方插件（如 dynamic_color 1.7.0）把 compileSdk 写死为 31，
// 但其传递依赖的 androidx 库要求 32/34+，会在 checkReleaseAarMetadata 阶段失败。
// 这里在子项目评估后统一把 compileSdk 抬到 36（与 app 模块一致），反射调用以兼容新旧 AGP DSL。
subprojects {
    val overrideSdk: () -> Unit = {
        val androidExt = extensions.findByName("android")
        if (androidExt != null) {
            try {
                val methods = androidExt.javaClass.methods
                val setter = methods.firstOrNull {
                    it.name in listOf("setCompileSdk", "setCompileSdkVersion") && it.parameterCount == 1
                } ?: methods.firstOrNull {
                    it.name == "compileSdkVersion" && it.parameterCount == 1
                }
                setter?.invoke(androidExt, 36)
            } catch (e: Exception) {
                println("[compileSdk override] ${project.name}: ${e.message}")
            }
        }
    }
    // app 模块因 evaluationDependsOn 可能已评估完成，直接覆盖；其余模块在评估结束后再覆盖，
    // 避免对已评估项目调用 afterEvaluate 抛出 InvalidUserCodeException。
    if (state.executed) {
        overrideSdk()
    } else {
        afterEvaluate { overrideSdk() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
