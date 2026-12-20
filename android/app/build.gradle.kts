plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.kidtime.kidtime"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.kidtime.kidtime"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26 // ADR-001: máy con Android 8.0+ (UsageStatsManager)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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

dependencies {
    // Service ghi usage, pin, lần online cuối lên Firestore khi app đã đóng
    // (FirestoreSync, ADR-005). Cùng BoM với FlutterFire (firebase_core 5.2.0)
    // để Dart và Kotlin dùng chung một bản SDK và một phiên đăng nhập.
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-firestore")
    implementation("com.google.firebase:firebase-auth")

    // Unit test JVM cho RuleEngine (NFR-12): cd android; ./gradlew :app:testDebugUnitTest
    testImplementation("junit:junit:4.13.2")
    // android.jar chỉ có org.json dạng stub ("not mocked"); bản thật để đọc rule_cases.json.
    testImplementation("org.json:json:20240303")
}

// Bộ ca dùng chung với test Dart (test/domain/rule_cases.json, chạy bởi RuleCasesTest).
tasks.withType<Test>().configureEach {
    val ruleCases = rootProject.file("../test/domain/rule_cases.json")
    inputs.file(ruleCases)
    systemProperty("kidtime.ruleCases", ruleCases.absolutePath)
}
