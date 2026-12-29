package org.mewx.wenku8_flutter

import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** A single default-network observer per engine plus API 37 local-network permission checks. */
class NetworkStatusPlugin :
    FlutterPlugin,
    EventChannel.StreamHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {
    private val main = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var manager: ConnectivityManager? = null
    private var events: EventChannel? = null
    private var methods: MethodChannel? = null
    private var sink: EventChannel.EventSink? = null
    private var callback: ConnectivityManager.NetworkCallback? = null
    private var current: Network? = null
    private var capabilities: NetworkCapabilities? = null
    private var blocked = false
    private var last: String? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingLocalNetwork: MethodChannel.Result? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        manager = binding.applicationContext.getSystemService(ConnectivityManager::class.java)
        events = EventChannel(binding.binaryMessenger, "org.mewx.wenku8/network_events").also {
            it.setStreamHandler(this)
        }
        methods = MethodChannel(binding.binaryMessenger, "org.mewx.wenku8/network_status").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "current" -> result.success(snapshot())
                    "checkLocalNetwork" -> result.success(localNetworkStatus())
                    "requestLocalNetwork" -> requestLocalNetwork(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun localNetworkStatus(): String {
        if (Build.VERSION.SDK_INT < LOCAL_NETWORK_API) return "not_required"
        val context = appContext ?: return "unavailable"
        return if (context.checkSelfPermission(LOCAL_NETWORK_PERMISSION) == PackageManager.PERMISSION_GRANTED) {
            "granted"
        } else {
            "denied"
        }
    }

    private fun requestLocalNetwork(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < LOCAL_NETWORK_API) {
            result.success("not_required")
            return
        }
        if (localNetworkStatus() == "granted") {
            result.success("granted")
            return
        }
        if (pendingLocalNetwork != null) {
            result.error("busy", "本地网络权限请求正在进行", null)
            return
        }
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("NO_ACTIVITY", "请在应用页面授予本地网络权限", null)
            return
        }
        pendingLocalNetwork = result
        try {
            activity.requestPermissions(arrayOf(LOCAL_NETWORK_PERMISSION), LOCAL_NETWORK_REQUEST_CODE)
        } catch (_: Exception) {
            pendingLocalNetwork = null
            result.error("permission", "无法发起本地网络权限请求", null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != LOCAL_NETWORK_REQUEST_CODE) return false
        val pending = pendingLocalNetwork ?: return false
        pendingLocalNetwork = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pending.success(if (granted) "granted" else "denied")
        return true
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    private fun detachActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        pendingLocalNetwork?.let { pending ->
            pendingLocalNetwork = null
            pending.error("NO_ACTIVITY", "本地网络权限请求已中断", null)
        }
    }

    override fun onDetachedFromActivity() = detachActivity()
    override fun onDetachedFromActivityForConfigChanges() = detachActivity()
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    private fun classify(caps: NetworkCapabilities?, blocked: Boolean = false): String =
        NetworkStatePolicy.classify(
            caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
            caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true,
            blocked,
        )

    private fun snapshot(): String {
        val service = manager ?: return "unknown"
        return try {
            val network = service.activeNetwork ?: return "offline"
            classify(service.getNetworkCapabilities(network))
        } catch (_: SecurityException) { "unknown" }
    }

    private fun publish(state: String) {
        if (last == state) return
        last = state
        sink?.success(state)
    }

    override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink) {
        stop()
        sink = eventSink
        val service = manager ?: run { publish("unknown"); return }
        val observer = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) { main.post {
                if (sink !== eventSink) return@post
                current = network; capabilities = null; blocked = false
                publish("checking")
            } }
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) { main.post {
                if (sink !== eventSink || current != network) return@post
                capabilities = caps
                publish(classify(caps, blocked))
            } }
            override fun onLost(network: Network) { main.post {
                // A late loss from the previous default must not hide a newly connected network.
                if (sink !== eventSink || current != network) return@post
                current = null; capabilities = null; blocked = false
                publish("offline")
            } }
            override fun onBlockedStatusChanged(network: Network, isBlocked: Boolean) { main.post {
                if (sink !== eventSink || current != network) return@post
                blocked = isBlocked
                publish(classify(capabilities, blocked))
            } }
        }
        try {
            service.registerDefaultNetworkCallback(observer)
            callback = observer
            current = service.activeNetwork
            capabilities = current?.let(service::getNetworkCapabilities)
            publish(if (current == null) "offline" else classify(capabilities))
        } catch (_: SecurityException) { publish("unknown") }
    }

    override fun onCancel(arguments: Any?) = stop()

    private fun stop() {
        callback?.let { observer ->
            try { manager?.unregisterNetworkCallback(observer) } catch (_: IllegalArgumentException) { }
        }
        callback = null; sink = null; current = null; capabilities = null; last = null; blocked = false
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        detachActivity()
        stop()
        events?.setStreamHandler(null); methods?.setMethodCallHandler(null)
        events = null; methods = null; manager = null; appContext = null
    }

    private companion object {
        const val LOCAL_NETWORK_API = 37
        const val LOCAL_NETWORK_PERMISSION = "android.permission.ACCESS_LOCAL_NETWORK"
        const val LOCAL_NETWORK_REQUEST_CODE = 3701
    }
}
