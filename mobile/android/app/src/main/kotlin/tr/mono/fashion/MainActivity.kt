package tr.mono.fashion

import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingIsLight: Boolean? = null
    private var iconChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        iconChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kolekt/app_icon")
        iconChannel?.setMethodCallHandler { call, result ->
            if (call.method != "syncAppIcon") {
                result.notImplemented()
            } else {
                val isLight = (call.arguments as? Map<*, *>)?.get("isLight") as? Boolean
                if (isLight == null) {
                    result.error("INVALID_ARGUMENT", "isLight must be a boolean", null)
                } else {
                    pendingIsLight = isLight
                    result.success(null)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        iconChannel?.setMethodCallHandler(null)
        iconChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStop() {
        super.onStop()
        val light = pendingIsLight ?: return
        if (isChangingConfigurations) return
        try {
            val pm = packageManager
            val darkAlias = ComponentName(this, "$packageName.DarkLauncherAlias")
            val lightAlias = ComponentName(this, "$packageName.LightLauncherAlias")
            val target = if (light) lightAlias else darkAlias
            val previous = if (light) darkAlias else lightAlias

            // DEFAULT inherits the manifest, where only DarkLauncherAlias is enabled.
            fun enabled(alias: ComponentName): Boolean =
                when (pm.getComponentEnabledSetting(alias)) {
                    PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> alias == darkAlias
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                    else -> false
                }

            // Always leave a launcher entry, even if the second operation fails.
            if (!enabled(target)) {
                pm.setComponentEnabledSetting(
                    target, PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
            if (enabled(previous)) {
                pm.setComponentEnabledSetting(
                    previous, PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
            pendingIsLight = null
        } catch (error: RuntimeException) {
            // Keep the request for the next stop and reconcile both aliases again.
            Log.w("KolektIcon", "Launcher icon update deferred", error)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        preferHighRefreshRate()
    }

    @Suppress("DEPRECATION")
    private fun preferHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return

        val screen = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            windowManager.defaultDisplay
        } ?: return

        val current = screen.mode
        val fastest = screen.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return

        val params = window.attributes
        if (params.preferredDisplayModeId != fastest.modeId) {
            params.preferredDisplayModeId = fastest.modeId
            window.attributes = params
        }
    }
}
