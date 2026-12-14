plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

val testSigningStore = providers.environmentVariable("WN_ANDROID_TEST_STORE")
val testSigningPassword = providers.environmentVariable("WN_ANDROID_TEST_PASSWORD")

android {
    if (testSigningStore.isPresent) {
        signingConfigs.create("compatibleTest") {
            storeFile = file(testSigningStore.get())
            storePassword = testSigningPassword.get()
            keyAlias = "privatedocs-test"
            keyPassword = testSigningPassword.get()
            storeType = "PKCS12"
        }
        buildTypes.getByName("debug") {
            signingConfig = signingConfigs.getByName("compatibleTest")
        }
    }
    namespace = "online.anwaning.privatedocs"
    compileSdk = 35
    buildToolsVersion = "35.0.0"
    defaultConfig {
        applicationId = "online.anwaning.privatedocs"
        minSdk = 28
        targetSdk = 35
        versionCode = 3
        versionName = "0.1.2"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        ndk { abiFilters += "arm64-v8a" }
    }
    buildFeatures { compose = true }
    sourceSets.named("main") { assets.srcDir("../../../shared/runtime") }
    sourceSets.named("androidTest") { assets.srcDir("src/test/resources") }
    externalNativeBuild { cmake { path = file("src/main/cpp/CMakeLists.txt"); version = "3.31.5" } }
    ndkVersion = "29.0.14206865"
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
kotlin { jvmToolchain(17) }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.01.01"))
    implementation("androidx.activity:activity-compose:1.10.0")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation(platform("androidx.compose:compose-bom:2025.01.01"))
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    androidTestImplementation("androidx.test:runner:1.6.2")
}
