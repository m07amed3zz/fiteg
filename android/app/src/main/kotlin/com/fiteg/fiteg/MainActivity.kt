package com.fiteg.fiteg

import android.Manifest
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Hosts the Credential Manager sign-in used by `lib/core/auth/google_auth.dart`.
 * The system bottom sheet lists the Google accounts on the device; no browser
 * and no WebView are involved.
 */
class MainActivity : FlutterActivity() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fiteg/google_auth")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "signIn" -> {
                        val clientId = call.argument<String>("serverClientId")
                        if (clientId.isNullOrBlank() || clientId.startsWith("REPLACE_ME")) {
                            result.error("no_client_id", "Google client ID is not configured", null)
                            return@setMethodCallHandler
                        }
                        signIn(clientId, result)
                    }
                    "signOut" -> scope.launch {
                        try {
                            CredentialManager.create(this@MainActivity)
                                .clearCredentialState(ClearCredentialStateRequest())
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fiteg/permissions")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(permissionStatus())
                    "open" -> result.success(openSetting(call.argument<String>("what") ?: ""))
                    else -> result.notImplemented()
                }
            }
    }

    /// Which of the app's permissions the system currently grants, and a way
    /// to open the exact system page that grants each one. HyperOS hides some
    /// of these several levels down, so the app takes him straight there.
    private fun permissionStatus(): Map<String, Any> {
        val notifications = NotificationManagerCompat.from(this).areNotificationsEnabled()
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        val battery = power.isIgnoringBatteryOptimizations(packageName)
        val camera = ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        val activity =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
                ContextCompat.checkSelfPermission(this, Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED
        return mapOf(
            "notifications" to notifications,
            "exactAlarm" to exact,
            "battery" to battery,
            "camera" to camera,
            "activity" to activity
        )
    }

    /// Opens the system page for one permission. Returns false when this phone
    /// has no such page, so the screen can say so instead of doing nothing.
    private fun openSetting(what: String): Boolean {
        val intent = when (what) {
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            "exact" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
            }
            "battery" -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
            "batteryList" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            "health" -> Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS")
                .putExtra("androidx.health.extra.provider_package_name", packageName)
            "camera" -> {
                requestPermissions(arrayOf(Manifest.permission.CAMERA), 44)
                return true
            }
            "activity" -> {
                requestPermissions(arrayOf(Manifest.permission.ACTIVITY_RECOGNITION), 45)
                return true
            }
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        return try {
            startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: Exception) {
            // The direct battery dialog is not on every build: the list is.
            if (what == "battery") {
                try {
                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    return true
                } catch (_: Exception) {
                }
            }
            false
        }
    }

    private fun signIn(serverClientId: String, result: MethodChannel.Result) {
        scope.launch {
            try {
                val option = GetGoogleIdOption.Builder()
                    .setFilterByAuthorizedAccounts(false)
                    .setServerClientId(serverClientId)
                    .setAutoSelectEnabled(false)
                    .build()
                val request = GetCredentialRequest.Builder()
                    .addCredentialOption(option)
                    .build()
                val response = CredentialManager.create(this@MainActivity)
                    .getCredential(context = this@MainActivity, request = request)
                val credential = response.credential
                if (credential is CustomCredential &&
                    credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                ) {
                    val google = GoogleIdTokenCredential.createFrom(credential.data)
                    result.success(
                        mapOf(
                            "idToken" to google.idToken,
                            "email" to google.id,
                            "displayName" to google.displayName,
                            "photoUrl" to google.profilePictureUri?.toString()
                        )
                    )
                } else {
                    result.error("unexpected_credential", "Credential is not a Google ID token", null)
                }
            } catch (e: GetCredentialCancellationException) {
                result.error("canceled", "Sign-in canceled", null)
            } catch (e: GetCredentialException) {
                // The type is the only thing that separates "no Google account on
                // this phone" from "this build's certificate is not registered",
                // and the screen used to show one line for both.
                val type = e.type ?: ""
                val code = when {
                    type.contains("NoCredential", ignoreCase = true) -> "no_credentials"
                    type.contains("ProviderConfiguration", ignoreCase = true) -> "provider_config"
                    type.contains("Unsupported", ignoreCase = true) -> "unsupported"
                    else -> "credential_error"
                }
                result.error(code, "${type}: ${e.message ?: ""}", null)
            } catch (e: Exception) {
                result.error("error", e.message, null)
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
