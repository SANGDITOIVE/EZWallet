package com.sangditoive.ezwallet.plugins

import android.annotation.SuppressLint
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.ServiceWorkerClientCompat
import androidx.webkit.ServiceWorkerControllerCompat
import androidx.webkit.WebMessageCompat
import androidx.webkit.WebViewAssetLoader
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayInputStream
import java.io.File
import java.nio.charset.StandardCharsets
import java.util.concurrent.atomic.AtomicBoolean

object PluginWebViewSupport {
    private val serviceWorkerLocked = AtomicBoolean(false)

    fun checkSupport(context: Context): Map<String, Any?> {
        val webMessageSupported =
            WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)
        val documentStartSupported =
            WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)
        val swBasicSupported =
            WebViewFeature.isFeatureSupported(WebViewFeature.SERVICE_WORKER_BASIC_USAGE)
        val webViewPkg = try {
            WebViewCompat.getCurrentWebViewPackage(context)
        } catch (_: Throwable) {
            null
        }
        return mapOf(
            "canOpenSandbox" to webMessageSupported,
            "webMessageListenerSupported" to webMessageSupported,
            "documentStartScriptSupported" to documentStartSupported,
            "serviceWorkerBasicUsageSupported" to swBasicSupported,
            "androidSdkInt" to Build.VERSION.SDK_INT,
            "webViewPackageName" to (webViewPkg?.packageName ?: "unknown"),
            "webViewVersionName" to (webViewPkg?.versionName ?: "unknown")
        )
    }

    /**
     * Fails closed for all ServiceWorker requests across the WebView process when supported.
     */
    fun ensureServiceWorkerFailClosed() {
        if (!serviceWorkerLocked.compareAndSet(false, true)) return
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.SERVICE_WORKER_BASIC_USAGE)) return
        try {
            ServiceWorkerControllerCompat.getInstance().setServiceWorkerClient(
                object : ServiceWorkerClientCompat() {
                    override fun shouldInterceptRequest(request: WebResourceRequest): WebResourceResponse {
                        return forbiddenResponse("ServiceWorker network blocked by EZWallet sandbox")
                    }
                }
            )
        } catch (_: Throwable) {
            // Keep CSP worker-src 'none' as defense-in-depth.
        }
    }

    fun forbiddenResponse(message: String): WebResourceResponse {
        val bytes = message.toByteArray(StandardCharsets.UTF_8)
        return WebResourceResponse(
            "text/plain",
            "utf-8",
            403,
            "Forbidden",
            mapOf(
                "Cache-Control" to "no-store",
                "X-Content-Type-Options" to "nosniff"
            ),
            ByteArrayInputStream(bytes)
        )
    }

    fun notFoundResponse(message: String): WebResourceResponse {
        val bytes = message.toByteArray(StandardCharsets.UTF_8)
        return WebResourceResponse(
            "text/plain",
            "utf-8",
            404,
            "Not Found",
            mapOf(
                "Cache-Control" to "no-store",
                "X-Content-Type-Options" to "nosniff"
            ),
            ByteArrayInputStream(bytes)
        )
    }
}

class PluginSandboxWebViewFactory(
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val creationParams = (args as? Map<String, Any?>) ?: emptyMap()
        return PluginSandboxWebView(context, messenger, viewId, creationParams)
    }
}

class PluginSandboxWebView(
    private val context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    creationParams: Map<String, Any?>
) : PlatformView {
    companion object {
        const val VIEW_TYPE = "com.sangditoive.ezwallet/plugin_sandbox_webview"
        private const val BRIDGE_OBJECT_NAME = "ezwalletNative"
        private const val MAX_BRIDGE_PAYLOAD_BYTES = 128 * 1024 // 128 KB

        // Strict offline CSP for Phase 0: blocks network connect, WS, beacon, frames, workers, form submit.
        private const val PHASE0_CSP =
            "default-src 'self' 'unsafe-inline'; " +
                "script-src 'self' 'unsafe-inline'; " +
                "style-src 'self' 'unsafe-inline'; " +
                "connect-src 'none'; " +
                "img-src 'self' data:; " +
                "media-src 'none'; " +
                "font-src 'self'; " +
                "frame-src 'none'; " +
                "child-src 'none'; " +
                "worker-src 'none'; " +
                "object-src 'none'; " +
                "form-action 'none'; " +
                "base-uri 'none';"

        private fun buildBootstrapJs(pluginId: String, version: String, origin: String): String {
            return """
                (function() {
                  if (window.ezwallet) return;
                  var pending = Object.create(null);
                  var seq = 0;
                  function onNativeReply(raw) {
                    try {
                      var msg = typeof raw === 'string' ? JSON.parse(raw) : raw;
                      if (!msg || !msg.id || !pending[msg.id]) return;
                      var entry = pending[msg.id];
                      delete pending[msg.id];
                      if (msg.ok) {
                        entry.resolve(msg.result);
                      } else {
                        entry.reject(new Error((msg.error && msg.error.message) || 'Bridge error'));
                      }
                    } catch (_) {}
                  }
                  if (window.$BRIDGE_OBJECT_NAME) {
                    if (typeof window.$BRIDGE_OBJECT_NAME.addEventListener === 'function') {
                      window.$BRIDGE_OBJECT_NAME.addEventListener('message', function(ev) {
                        onNativeReply(ev && ev.data);
                      });
                    } else {
                      window.$BRIDGE_OBJECT_NAME.onmessage = function(ev) {
                        onNativeReply(ev && ev.data);
                      };
                    }
                  }
                  var api = {
                    pluginId: "$pluginId",
                    version: "$version",
                    origin: "$origin",
                    invoke: function(method, params) {
                      return new Promise(function(resolve, reject) {
                        if (!window.$BRIDGE_OBJECT_NAME || typeof window.$BRIDGE_OBJECT_NAME.postMessage !== 'function') {
                          reject(new Error('BRIDGE_UNAVAILABLE'));
                          return;
                        }
                        var id = 'req_' + (++seq);
                        pending[id] = { resolve: resolve, reject: reject };
                        try {
                          window.$BRIDGE_OBJECT_NAME.postMessage(JSON.stringify({
                            id: id,
                            method: String(method || ''),
                            params: params || {}
                          }));
                        } catch (err) {
                          delete pending[id];
                          reject(err);
                        }
                      });
                    },
                    haptic: function(type) {
                      return api.invoke('ui.haptic', { type: String(type || 'tap') }).catch(function() {});
                    },
                    signalReady: function() {
                      return api.invoke('bridge.ready', { version: "$version" });
                    }
                  };
                  Object.freeze(api);
                  Object.defineProperty(window, 'ezwallet', {
                    value: api,
                    writable: false,
                    configurable: false
                  });
                  try {
                    var lastHapticAt = 0;
                    function classifyHaptic(target) {
                      if (!target || typeof target.closest !== 'function') return null;
                      if (target.closest('[data-no-haptic]')) return null;
                      var el = target.closest(
                        'input[type="checkbox"],input[type="radio"],[role="switch"],.ez-seg-btn,.ez-pill,[role="tab"],select,button,.ez-btn,.ez-row[onclick],.ez-row[data-action],a[href],[role="button"]'
                      );
                      if (!el || el.disabled) return null;
                      if (el.matches('input[type="checkbox"],input[type="radio"],[role="switch"]')) return 'toggle';
                      if (el.matches('.ez-seg-btn,.ez-pill,[role="tab"],select')) return 'select';
                      return 'tap';
                    }
                    document.addEventListener('pointerdown', function(ev) {
                      try {
                        var now = Date.now();
                        if (now - lastHapticAt < 50) return;
                        var kind = classifyHaptic(ev.target);
                        if (!kind) return;
                        lastHapticAt = now;
                        api.haptic(kind);
                      } catch (_) {}
                    }, { capture: true, passive: true });
                  } catch (_) {}
                })();
            """.trimIndent()
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val container = FrameLayout(context)
    private val channel = MethodChannel(messenger, "com.sangditoive.ezwallet/plugin_bridge_$viewId")
    private val initialParams: Map<String, Any?> = creationParams
    private var started = false
    private var webView: WebView? = null
    private var lastReplyProxy: JavaScriptReplyProxy? = null
    private var disposed = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    if (!started && !disposed) {
                        started = true
                        mainHandler.post {
                            if (!disposed) {
                                initializeSandbox(initialParams)
                            }
                        }
                    }
                    result.success(true)
                }
                "replyToPlugin" -> {
                    val payload = call.argument<String>("payload") ?: "{}"
                    val proxy = lastReplyProxy
                    if (proxy != null && !disposed) {
                        mainHandler.post {
                            try {
                                proxy.postMessage(payload)
                                result.success(true)
                            } catch (e: Throwable) {
                                result.error("REPLY_ERR", e.message, null)
                            }
                        }
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun initializeSandbox(params: Map<String, Any?>) {
        val pluginId = (params["pluginId"] as? String)?.trim() ?: ""
        val version = (params["version"] as? String)?.trim() ?: ""
        val entryPathRaw = (params["entryPath"] as? String)?.trim() ?: "index.html"
        val simulateMissingBridge = (params["simulateMissingWebMessageListener"] as? Boolean) ?: false
        val bgColorArgb = (params["bgColorArgb"] as? Number)?.toInt()
        val themeCss = (params["themeCss"] as? String)?.takeIf { it.isNotBlank() }

        if (bgColorArgb != null) {
            container.setBackgroundColor(bgColorArgb)
        }

        // 1. Runtime capability check (Fail-Closed: never downgrade to addJavascriptInterface).
        val webMessageSupported =
            !simulateMissingBridge &&
                WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)
        if (!webMessageSupported) {
            emitError(
                code = "UNSUPPORTED_WEBVIEW",
                message = "Android System WebView trên thiết bị chưa hỗ trợ WEB_MESSAGE_LISTENER. Vui lòng cập nhật Android System WebView trên Google Play."
            )
            return
        }

        // 2. Validate & resolve canonical plugin directory + entry file via PluginPaths.
        val versionDir: File
        val entryFile: File
        val normalizedEntryPath: String
        val expectedHost: String
        val expectedOrigin: String
        try {
            normalizedEntryPath = PluginPaths.normalizeEntryPath(entryPathRaw)
            versionDir = PluginPaths.resolvePluginVersionDir(context, pluginId, version)
            entryFile = PluginPaths.resolvePluginEntryFile(versionDir, normalizedEntryPath)
            expectedHost = PluginPaths.originHostForPlugin(pluginId)
            expectedOrigin = PluginPaths.originUrlForPlugin(pluginId)
        } catch (e: IllegalArgumentException) {
            emitError("INVALID_PLUGIN_PATH", e.message ?: "Đường dẫn plugin không hợp lệ")
            return
        }

        if (!versionDir.isDirectory || !entryFile.isFile) {
            emitError(
                "MISSING_PLUGIN_FILES",
                "Không tìm thấy tệp plugin tại ${entryFile.canonicalPath}"
            )
            return
        }

        PluginWebViewSupport.ensureServiceWorkerFailClosed()

        // 3. Create & harden WebView.
        val wv = WebView(context)
        webView = wv
        if (bgColorArgb != null) {
            wv.setBackgroundColor(bgColorArgb)
        }
        container.addView(
            wv,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        val settings = wv.settings
        settings.javaScriptEnabled = true
        settings.allowFileAccess = false
        settings.allowContentAccess = false
        @Suppress("DEPRECATION")
        settings.allowFileAccessFromFileURLs = false
        @Suppress("DEPRECATION")
        settings.allowUniversalAccessFromFileURLs = false
        settings.setGeolocationEnabled(false)
        settings.domStorageEnabled = false
        settings.databaseEnabled = false
        settings.cacheMode = WebSettings.LOAD_NO_CACHE
        settings.setSupportMultipleWindows(false)
        settings.javaScriptCanOpenWindowsAutomatically = false
        settings.mediaPlaybackRequiresUserGesture = true
        settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW

        try {
            val cm = CookieManager.getInstance()
            cm.setAcceptCookie(false)
            cm.setAcceptThirdPartyCookies(wv, false)
        } catch (_: Throwable) {}

        val assetLoader = WebViewAssetLoader.Builder()
            .setDomain(expectedHost)
            .addPathHandler("/", WebViewAssetLoader.InternalStoragePathHandler(context, versionDir))
            .build()

        val bootstrapJs = buildBootstrapJs(pluginId, version, expectedOrigin)
        val docStartSupported =
            WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)

        // 4. Register secure WebMessageListener pinned strictly to this plugin's origin + main frame.
        WebViewCompat.addWebMessageListener(
            wv,
            BRIDGE_OBJECT_NAME,
            setOf(expectedOrigin)
        ) { _, message: WebMessageCompat, sourceOrigin: Uri, isMainFrame: Boolean, replyProxy: JavaScriptReplyProxy ->
            if (disposed) return@addWebMessageListener
            if (!isMainFrame || sourceOrigin.toString() != expectedOrigin) {
                emitSecurityEvent(
                    layer = "native_bridge",
                    action = "blocked_message",
                    detail = "isMainFrame=$isMainFrame origin=$sourceOrigin"
                )
                return@addWebMessageListener
            }
            val data = message.data ?: return@addWebMessageListener
            val byteLen = data.toByteArray(StandardCharsets.UTF_8).size
            if (byteLen > MAX_BRIDGE_PAYLOAD_BYTES) {
                replyProxy.postMessage(
                    """{"id":"","ok":false,"error":{"code":"PAYLOAD_TOO_LARGE","message":"Bridge payload exceeds 128 KB"}}"""
                )
                return@addWebMessageListener
            }
            lastReplyProxy = replyProxy
            mainHandler.post {
                if (!disposed) {
                    channel.invokeMethod(
                        "onBridgeMessage",
                        mapOf(
                            "pluginId" to pluginId,
                            "version" to version,
                            "origin" to sourceOrigin.toString(),
                            "payload" to data
                        )
                    )
                }
            }
        }

        if (docStartSupported) {
            WebViewCompat.addDocumentStartJavaScript(wv, bootstrapJs, setOf(expectedOrigin))
        }

        // 5. Fail-closed WebViewClient: never return null from shouldInterceptRequest.
        wv.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(
                view: WebView,
                request: WebResourceRequest
            ): WebResourceResponse {
                val uri = request.url
                val method = request.method ?: "GET"
                val isAllowedOrigin =
                    uri.scheme.equals("https", ignoreCase = true) &&
                        uri.host.equals(expectedHost, ignoreCase = true)

                if (!method.equals("GET", ignoreCase = true) || !isAllowedOrigin) {
                    emitSecurityEvent(
                        layer = "native_intercept",
                        action = "blocked_request",
                        detail = "$method $uri"
                    )
                    return PluginWebViewSupport.forbiddenResponse(
                        "Blocked by EZWallet sandbox ($method $uri)"
                    )
                }

                val assetResponse = try {
                    assetLoader.shouldInterceptRequest(uri)
                } catch (_: Throwable) {
                    null
                }

                if (assetResponse == null) {
                    // Fail-closed: NEVER return null so WebView never falls through to network.
                    emitSecurityEvent(
                        layer = "native_asset_loader",
                        action = "blocked_missing_or_escape",
                        detail = uri.toString()
                    )
                    return PluginWebViewSupport.notFoundResponse(
                        "Plugin asset not found or outside sandbox"
                    )
                }

                val headers = HashMap<String, String>()
                assetResponse.responseHeaders?.let { headers.putAll(it) }
                headers["Content-Security-Policy"] = PHASE0_CSP
                headers["X-Content-Type-Options"] = "nosniff"
                headers["Cache-Control"] = "no-store"
                assetResponse.responseHeaders = headers

                val mime = assetResponse.mimeType ?: ""
                if (mime.startsWith("text/html", ignoreCase = true) &&
                    (!docStartSupported || themeCss != null)
                ) {
                    return injectIntoHtmlResponse(
                        original = assetResponse,
                        bootstrapJs = if (!docStartSupported) bootstrapJs else null,
                        themeCss = themeCss
                    )
                }
                return assetResponse
            }

            override fun shouldOverrideUrlLoading(
                view: WebView,
                request: WebResourceRequest
            ): Boolean {
                val uri = request.url
                val isAllowedOrigin =
                    uri.scheme.equals("https", ignoreCase = true) &&
                        uri.host.equals(expectedHost, ignoreCase = true)
                if (!isAllowedOrigin) {
                    emitSecurityEvent(
                        layer = "native_navigation",
                        action = "blocked_navigation",
                        detail = uri.toString()
                    )
                    return true
                }
                return false
            }
        }

        // Emit resolved canonical path for Phase 0A Dart-Kotlin path verification.
        emitHostInfo(
            mapOf(
                "pluginId" to pluginId,
                "version" to version,
                "origin" to expectedOrigin,
                "resolvedVersionDir" to versionDir.canonicalPath,
                "resolvedEntryFile" to entryFile.canonicalPath,
                "documentStartScriptSupported" to docStartSupported
            )
        )

        wv.loadUrl("$expectedOrigin/$normalizedEntryPath")
    }

    private fun injectIntoHtmlResponse(
        original: WebResourceResponse,
        bootstrapJs: String?,
        themeCss: String?
    ): WebResourceResponse {
        val statusCode = if (original.statusCode in 100..599) original.statusCode else 200
        val reasonPhrase = original.reasonPhrase?.takeIf { it.isNotBlank() } ?: "OK"
        val mimeType = original.mimeType ?: "text/html"
        val encoding = original.encoding ?: "utf-8"
        var rawBytes: ByteArray? = null
        return try {
            rawBytes = original.data.use { it.readBytes() }
            val html = String(rawBytes, StandardCharsets.UTF_8)
            val sb = StringBuilder()
            if (!themeCss.isNullOrBlank()) {
                val safeCss = themeCss.replace(Regex("</style", RegexOption.IGNORE_CASE), "<\\\\/style")
                sb.append("<style id=\"ezwallet-host-theme\">")
                sb.append(safeCss)
                sb.append("</style>")
            }
            if (!bootstrapJs.isNullOrBlank()) {
                sb.append("<script>")
                sb.append(bootstrapJs)
                sb.append("</script>")
            }
            val injection = sb.toString()
            if (injection.isEmpty()) {
                return WebResourceResponse(
                    mimeType,
                    encoding,
                    statusCode,
                    reasonPhrase,
                    original.responseHeaders,
                    ByteArrayInputStream(rawBytes)
                )
            }

            val headOpenRegex = Regex("<head(\\s[^>]*)?>", RegexOption.IGNORE_CASE)
            val match = headOpenRegex.find(html)
            val injected = if (match != null) {
                val insertAt = match.range.last + 1
                html.substring(0, insertAt) + injection + html.substring(insertAt)
            } else {
                injection + html
            }
            WebResourceResponse(
                mimeType,
                encoding,
                statusCode,
                reasonPhrase,
                original.responseHeaders,
                ByteArrayInputStream(injected.toByteArray(StandardCharsets.UTF_8))
            )
        } catch (_: Throwable) {
            if (rawBytes != null) {
                WebResourceResponse(
                    mimeType,
                    encoding,
                    statusCode,
                    reasonPhrase,
                    original.responseHeaders,
                    ByteArrayInputStream(rawBytes)
                )
            } else {
                original
            }
        }
    }

    private fun emitError(code: String, message: String) {
        mainHandler.post {
            if (!disposed) {
                channel.invokeMethod(
                    "onSandboxError",
                    mapOf("code" to code, "message" to message)
                )
            }
        }
    }

    private fun emitSecurityEvent(layer: String, action: String, detail: String) {
        mainHandler.post {
            if (!disposed) {
                channel.invokeMethod(
                    "onSecurityEvent",
                    mapOf("layer" to layer, "action" to action, "detail" to detail)
                )
            }
        }
    }

    private fun emitHostInfo(info: Map<String, Any?>) {
        mainHandler.post {
            if (!disposed) {
                channel.invokeMethod("onHostInfo", info)
            }
        }
    }

    override fun getView(): View = container

    override fun dispose() {
        disposed = true
        lastReplyProxy = null
        channel.setMethodCallHandler(null)
        webView?.let { wv ->
            try {
                if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
                    WebViewCompat.removeWebMessageListener(wv, BRIDGE_OBJECT_NAME)
                }
            } catch (_: Throwable) {}
            try {
                wv.stopLoading()
                wv.loadUrl("about:blank")
                wv.clearHistory()
                wv.removeAllViews()
                container.removeView(wv)
                wv.destroy()
            } catch (_: Throwable) {}
        }
        webView = null
    }
}
