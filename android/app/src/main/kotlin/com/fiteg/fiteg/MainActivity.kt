package com.fiteg.fiteg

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
