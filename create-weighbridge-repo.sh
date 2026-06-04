#!/usr/bin/env bash
set -euo pipefail

REPO_NAME=weighbridge-android
APP_ID=com.weighbridge.app
MIN_SDK=24
TARGET_SDK=33
KOTLIN_VERSION=1.9.10
AGP_VERSION=8.2.0
COMPOSE_VERSION=1.5.3
GRADLE_WRAPPER_VERSION=8.4

echo "Creating repo: $REPO_NAME"
rm -rf "$REPO_NAME"
mkdir "$REPO_NAME"
cd "$REPO_NAME"

git init

# Gradle wrapper
mkdir -p gradle/wrapper
cat > gradle/wrapper/gradle-wrapper.properties <<EOF
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-$GRADLE_WRAPPER_VERSION-bin.zip
EOF

cat > gradlew <<'EOF'
#!/usr/bin/env sh
exec gradle "$@"
EOF
chmod +x gradlew

# settings.gradle.kts
cat > settings.gradle.kts <<EOF
rootProject.name = "WeighbridgeApp"
EOF

# build.gradle.kts (root)
cat > build.gradle.kts <<EOF
plugins {
    kotlin("android") version "$KOTLIN_VERSION" apply false
    id("com.android.application") version "$AGP_VERSION" apply false
    id("org.jetbrains.kotlin.jvm") version "$KOTLIN_VERSION" apply false
}

task clean(type = Delete) {
    delete(rootProject.buildDir)
}
EOF

# app module
mkdir -p app/src/main/{java,res,assets}
mkdir -p app/src/main/java/$(echo $APP_ID | tr . /)
mkdir -p app/src/main/AndroidManifest.xml

cat > app/build.gradle.kts <<EOF
plugins {
    id("com.android.application")
    kotlin("android")
    kotlin("kapt")
}

android {
    namespace = "$APP_ID"
    compileSdk = $TARGET_SDK

    defaultConfig {
        applicationId = "$APP_ID"
        minSdk = $MIN_SDK
        targetSdk = $TARGET_SDK
        versionCode = 1
        versionName = "0.1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }

    buildFeatures {
        compose = true
    }
    composeOptions {
        kotlinCompilerExtensionVersion = "$COMPOSE_VERSION"
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.04.00")
    implementation(composeBom)
    androidTestImplementation(composeBom)

    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.9.0")

    // Compose
    implementation("androidx.activity:activity-compose:1.8.0")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui-tooling-preview")

    // Lifecycle & ViewModel
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.6.2")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.6.2")

    // Room
    implementation("androidx.room:room-runtime:2.6.1")
    kapt("androidx.room:room-compiler:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")

    // WorkManager
    implementation("androidx.work:work-runtime-ktx:2.8.1")

    // Retrofit & OkHttp
    implementation("com.squareup.retrofit2:retrofit:2.9.0")
    implementation("com.squareup.retrofit2:converter-moshi:2.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.11.0")

    // Coroutines
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")

    // CameraX (stub)
    implementation("androidx.camera:camera-core:1.2.3")
    implementation("androidx.camera:camera-camera2:1.2.3")
    implementation("androidx.camera:camera-lifecycle:1.2.3")
    implementation("androidx.camera:camera-view:1.3.0")

    // Security (Keystore)
    implementation("androidx.security:security-crypto:1.1.0-alpha04")

    // Timber (logging)
    implementation("com.jakewharton.timber:timber:5.0.1")
}
EOF

# AndroidManifest
cat > app/src/main/AndroidManifest.xml <<EOF
<manifest package="$APP_ID">
    <uses-permission android:name="android.permission.BLUETOOTH" />
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
    <uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE"/>

    <application
        android:label="Weighbridge"
        android:icon="@mipmap/ic_launcher"
        android:allowBackup="true">
        <activity android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
    </application>
</manifest>
EOF

# MainActivity.kt
MAIN_PKG_DIR=app/src/main/java/$(echo $APP_ID | tr . /)
cat > "$MAIN_PKG_DIR/MainActivity.kt" <<EOF
package $APP_ID

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
import timber.log.Timber

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Timber.plant(Timber.DebugTree())
        setContent {
            WeighbridgeApp()
        }
    }
}

@Composable
fun WeighbridgeApp() {
    MaterialTheme {
        Surface {
            MainScreen()
        }
    }
}

@Composable
fun MainScreen() {
    Text("Weighbridge — Android MVP (stub)")
}

@Preview(showBackground = true)
@Composable
fun DefaultPreview() {
    WeighbridgeApp()
}
EOF

# Sample data layer: entities and DAO
cat > "$MAIN_PKG_DIR/data.kt" <<EOF
package $APP_ID

import androidx.room.*
import kotlinx.coroutines.flow.Flow

@Entity
data class Ticket(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val ticketNo: String,
    val plate: String,
    val driver: String?,
    val inWeight: Double?,
    val outWeight: Double?,
    val netWeight: Double?,
    val status: String,
    val inTimestamp: Long?,
    val outTimestamp: Long?,
    val photoPath: String?,
    val notes: String?
)

@Dao
interface TicketDao {
    @Query("SELECT * FROM Ticket ORDER BY id DESC")
    fun all(): Flow<List<Ticket>>

    @Insert
    suspend fun insert(t: Ticket): Long

    @Update
    suspend fun update(t: Ticket)

    @Query("SELECT * FROM Ticket WHERE id = :id")
    suspend fun get(id: Long): Ticket?
}

@Database(entities = [Ticket::class], version = 1)
abstract class AppDatabase : RoomDatabase() {
    abstract fun ticketDao(): TicketDao
}
EOF

# Bluetooth SPP helper stub
cat > "$MAIN_PKG_DIR/BluetoothSppManager.kt" <<EOF
package $APP_ID

import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import kotlinx.coroutines.*
import timber.log.Timber
import java.io.InputStream
import java.util.*

class BluetoothSppManager {
    private val adapter: BluetoothAdapter? = BluetoothAdapter.getDefaultAdapter()
    private var socket: BluetoothSocket? = null
    private var readJob: Job? = null

    // Example UUID for SPP (may vary per device)
    private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")

    fun connect(mac: String, onConnected: () -> Unit = {}, onWeight: (Double, Boolean) -> Unit = { _, _ -> }) {
        val device: BluetoothDevice = adapter?.getRemoteDevice(mac) ?: run {
            Timber.e("No Bluetooth adapter")
            return
        }
        CoroutineScope(Dispatchers.IO).launch {
            try {
                socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                socket?.connect()
                onConnected()
                val input: InputStream? = socket?.inputStream
                val buffer = ByteArray(1024)
                val sb = StringBuilder()
                while (isActive) {
                    val len = input?.read(buffer) ?: break
                    if (len > 0) {
                        sb.append(String(buffer, 0, len))
                        // naive line parsing
                        val lines = sb.split(\"\\n\")
                        for (i in 0 until lines.size - 1) {
                            val line = lines[i].trim()
                            // parse numeric weight from line (vendor-specific: replace with parser)
                            val weight = line.filter { it.isDigit() || it=='.' }.takeIf { it.isNotEmpty() }?.toDoubleOrNull()
                            val stable = line.contains(\"ST\") || line.contains(\"OK\")
                            if (weight != null) {
                                onWeight(weight, stable)
                            }
                        }
                        sb.setLength(0)
                    }
                }
            } catch (e: Exception) {
                Timber.e(e, \"Bluetooth connect/read failed\")
            } finally {
                try { socket?.close() } catch(_: Exception) {}
            }
        }.also { readJob = it }
    }

    fun disconnect() {
        readJob?.cancel()
        try { socket?.close() } catch(_: Exception) {}
    }
}
EOF

# ESC/POS helper
cat > "$MAIN_PKG_DIR/EscPosPrinter.kt" <<EOF
package $APP_ID

import timber.log.Timber
import java.io.OutputStream
import java.nio.charset.Charset

object EscPosPrinter {
    private val charset: Charset = Charsets.UTF_8

    fun printTicket(output: OutputStream, ticket: Ticket) {
        try {
            val sb = StringBuilder()
            sb.append(\"\\n\")
            sb.append(\"*** COMPANY NAME ***\\n\")
            sb.append(\"Ticket: \${ticket.ticketNo}\\n\")
            sb.append(\"Plate: \${ticket.plate}\\n\")
            sb.append(\"In: \${ticket.inWeight ?: \"-\"} Out: \${ticket.outWeight ?: \"-\"}\\n\")
            sb.append(\"Net: \${ticket.netWeight ?: \"-\"}\\n\")
            sb.append(\"Driver: \${ticket.driver ?: \"-\"}\\n\")
            sb.append(\"-------------------------------\\n\")
            sb.append(\"Thank you\\n\\n\\n\")
            output.write(sb.toString().toByteArray(charset))
            output.flush()
        } catch (e: Exception) {
            Timber.e(e, \"Print failed\")
        }
    }
}
EOF

# WorkManager sync worker stub
cat > "$MAIN_PKG_DIR/SyncWorker.kt" <<EOF
package $APP_ID

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import timber.log.Timber

class SyncWorker(appContext: Context, params: WorkerParameters) : CoroutineWorker(appContext, params) {
    override suspend fun doWork(): Result {
        Timber.i(\"SyncWorker running (stub)\")
        // TODO: read unsynced tickets from DB and POST to backend
        return Result.success()
    }
}
EOF

# README
cat > README.md <<EOF
Weighbridge Android app (scaffold)
- package: $APP_ID
- minSdk: $MIN_SDK
- targetSdk: $TARGET_SDK

Includes:
- Jetpack Compose UI stub
- Room entities & DAO
- Bluetooth SPP manager stub
- ESC/POS print helper
- WorkManager sync worker stub

To build:
1. Ensure Android SDK, JDK installed.
2. From repo root: ./gradlew :app:assembleDebug

This scaffold is a starting point — implement scale protocol parsers, camera integration, backend APIs, and UI screens.
EOF

# .gitignore
cat > .gitignore <<EOF
.gradle
/local.properties
/.idea
*.iml
/build
.idea
*.keystore
EOF

# Initial commit
git add .
git commit -m "Initial scaffold: Weighbridge Android app (Kotlin, Compose, Room, Bluetooth SPP stub)"

echo "Repository $REPO_NAME created."
echo "To make a zip: cd .. && zip -r ${REPO_NAME}.zip ${REPO_NAME}"
echo "Script finished."
