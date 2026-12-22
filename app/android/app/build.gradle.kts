import javax.inject.Inject

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Android 8, the first with AAudio.
val oldestAndroid = 26

// The phone and the emulator. The app is built for these only, as the engine is.
val phoneKinds = listOf("arm64-v8a", "x86_64")

android {
    namespace = "io.github.sh4dowsix.sh4downome"
    compileSdk = flutter.compileSdkVersion
    // The one Flutter's packages ask for. It also builds the engine.
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Not that of the Qt app, so that both can be installed for the beta.
        applicationId = "io.github.sh4dowsix.sh4downome"
        minSdk = oldestAndroid
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            // In place of Flutter's list, which also has 32-bit phones.
            abiFilters.clear()
            abiFilters += phoneKinds
        }
    }

    buildTypes {
        release {
            // Until phase 6, which makes a properly signed release.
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

// The playback engine. Always optimised, because it has to keep up with the sound card.
abstract class BuildEngine @Inject constructor(private val exec: ExecOperations) : DefaultTask() {
    @get:Internal
    abstract val engineDir: DirectoryProperty

    @get:Input
    abstract val ndkDir: Property<String>

    @get:Input
    abstract val platform: Property<Int>

    @get:Input
    abstract val targets: ListProperty<String>

    @get:OutputDirectory
    abstract val libraries: DirectoryProperty

    init {
        // Cargo decides whether anything changed.
        outputs.upToDateWhen { false }
    }

    @TaskAction
    fun build() {
        exec.exec {
            workingDir = engineDir.get().asFile
            environment("ANDROID_NDK_HOME", ndkDir.get())
            val targetFlags = targets.get().flatMap { listOf("--target", it) }
            commandLine(
                listOf("cargo", "ndk") + targetFlags + listOf(
                    "--platform", platform.get().toString(),
                    "--output-dir", libraries.get().asFile.path,
                    "build", "--release", "--locked", "--package", "sh4downome-bridge",
                ),
            )
        }
    }
}

val buildEngine = tasks.register<BuildEngine>("buildEngine") {
    engineDir = rootProject.layout.projectDirectory.dir("../../engine")
    ndkDir = android.ndkDirectory.path
    platform = oldestAndroid
    targets = phoneKinds
}

androidComponents {
    onVariants { variant ->
        variant.sources.jniLibs?.addGeneratedSourceDirectory(buildEngine, BuildEngine::libraries)
    }
}

dependencies {
    // The tests of what Android asks of the app, in `src/test`.
    testImplementation("junit:junit:4.13.2")
}
