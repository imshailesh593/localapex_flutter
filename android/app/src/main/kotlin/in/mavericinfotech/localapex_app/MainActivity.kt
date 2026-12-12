package `in`.mavericinfotech.localapex_app

import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityManager
import com.google.android.play.core.integrity.StandardIntegrityManager.PrepareIntegrityTokenRequest
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityToken
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenProvider
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenRequest
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Bridges Play Integrity's StandardIntegrityManager - a Task/callback-based
 * Google Play Services API with no official Dart wrapper - to a single
 * MethodChannel the Dart side calls into. Two steps, matching Google's own
 * two-step flow: "prepare" is the slow one (a few seconds, up to 5/minute
 * per app instance) and is meant to happen once well ahead of when a token
 * is actually needed; "requestToken" is the fast per-check call that reuses
 * whatever "prepare" already warmed up.
 */
// FlutterFragmentActivity, not FlutterActivity: RevenueCat's paywall and Customer
// Center (purchases_ui_flutter) are fragment-based and fail to open otherwise.
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "in.mavericinfotech.localapex/play_integrity"
    private var tokenProvider: StandardIntegrityTokenProvider? = null

    override fun onResume() {
        super.onResume()
        useFastestRefreshRate()
    }

    /**
     * Many Android phones run an app at 60 Hz until it asks for more. This
     * picks the highest rate the screen offers at its current resolution, so
     * scrolling runs at 90 or 120 where the phone can. The system can still
     * lower it, in battery saver for example. Nothing is drawn while the app
     * is still, so it does not cost battery when nobody is touching it.
     */
    private fun useFastestRefreshRate() {
        val screen = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display
            else @Suppress("DEPRECATION") windowManager.defaultDisplay) ?: return
        val now = screen.mode
        val best = screen.supportedModes
            .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        if (window.attributes.preferredDisplayModeId != best.modeId) {
            window.attributes = window.attributes.apply { preferredDisplayModeId = best.modeId }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "prepare" -> {
                    val cloudProjectNumber = (call.argument<Any>("cloudProjectNumber") as? Number)?.toLong()
                    if (cloudProjectNumber == null) {
                        result.error("bad_args", "cloudProjectNumber is required", null)
                        return@setMethodCallHandler
                    }
                    val manager = IntegrityManagerFactory.createStandard(applicationContext)
                    manager.prepareIntegrityToken(
                        PrepareIntegrityTokenRequest.builder()
                            .setCloudProjectNumber(cloudProjectNumber)
                            .build()
                    )
                        .addOnSuccessListener { provider: StandardIntegrityTokenProvider ->
                            tokenProvider = provider
                            result.success(true)
                        }
                        .addOnFailureListener { e -> result.error("prepare_failed", e.message, null) }
                }
                "requestToken" -> {
                    val provider = tokenProvider
                    if (provider == null) {
                        result.error("not_prepared", "Call prepare() first", null)
                        return@setMethodCallHandler
                    }
                    val requestHash = call.argument<String>("requestHash")
                    val builder = StandardIntegrityTokenRequest.builder()
                    if (!requestHash.isNullOrEmpty()) builder.setRequestHash(requestHash)
                    provider.request(builder.build())
                        .addOnSuccessListener { token: StandardIntegrityToken -> result.success(token.token()) }
                        .addOnFailureListener { e -> result.error("request_failed", e.message, null) }
                }
                else -> result.notImplemented()
            }
        }
    }
}
