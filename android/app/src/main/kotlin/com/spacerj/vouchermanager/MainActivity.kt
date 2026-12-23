package com.spacerj.vouchermanager

import android.app.Dialog
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.HttpURLConnection
import java.net.URL

/**
 * Space RJ Voucher Manager — native bridge.
 *
 * Two jobs live here:
 *  1. A small in-app browser for Ruijie Cloud portal sign-in (the official
 *     SSO page). Only the resulting session cookies are handed back to Dart.
 *  2. POSTing portal "webproxy" envelopes with those cookies, used for
 *     MAC block / unblock (Ruijie's public OpenAPI has no client-block API).
 */
class MainActivity : FlutterActivity() {

    private val channelName = "com.spacerj.voucher/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "portalLogin" -> {
                        val baseUrl = call.argument<String>("baseUrl")
                            ?: "https://cloud-as.ruijienetworks.com"
                        openPortalLogin(baseUrl, result)
                    }
                    "portalPost" -> {
                        val baseUrl = call.argument<String>("baseUrl") ?: ""
                        val apiPath = call.argument<String>("apiPath") ?: ""
                        val envelope = call.argument<String>("envelope") ?: "{}"
                        val cookies = call.argument<String>("cookies") ?: ""
                        portalPost(baseUrl, apiPath, envelope, cookies, result)
                    }
                    "portalClearCookies" -> {
                        try {
                            CookieManager.getInstance().removeAllCookies(null)
                            CookieManager.getInstance().flush()
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        val ok = try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun openPortalLogin(baseUrlRaw: String, result: MethodChannel.Result) {
        val baseUrl = baseUrlRaw.trim().trimEnd('/')
        val ssoUrl = "$baseUrl/webproxy/sso/back"
        val host = try {
            Uri.parse(baseUrl).host ?: ""
        } catch (_: Exception) {
            ""
        }

        runOnUiThread {
            val dialog = Dialog(this, android.R.style.Theme_DeviceDefault_Light_NoActionBar)
            var finished = false

            fun finish(value: Map<String, Any?>?) {
                if (finished) return
                finished = true
                try {
                    if (dialog.isShowing) dialog.dismiss()
                } catch (_: Exception) {
                }
                result.success(value)
            }

            val root = LinearLayout(this)
            root.orientation = LinearLayout.VERTICAL
            root.setBackgroundColor(Color.WHITE)

            val header = LinearLayout(this)
            header.orientation = LinearLayout.HORIZONTAL
            header.gravity = android.view.Gravity.CENTER_VERTICAL
            header.setBackgroundColor(Color.parseColor("#F1F5F9"))
            header.setPadding(dp(16), dp(6), dp(8), dp(6))

            val title = TextView(this)
            title.text = "Ruijie Cloud Sign in"
            title.textSize = 17f
            title.setTextColor(Color.parseColor("#0B1530"))
            header.addView(
                title,
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            )

            val close = TextView(this)
            close.text = "✕"
            close.textSize = 22f
            close.setTextColor(Color.parseColor("#334155"))
            close.setPadding(dp(12), dp(8), dp(12), dp(8))
            close.setOnClickListener { finish(null) }
            header.addView(close, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            root.addView(header, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))

            val progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal)
            progress.isIndeterminate = true
            root.addView(progress, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3)))

            val web = WebView(this)
            web.layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
            root.addView(web)

            dialog.setContentView(root)
            dialog.window?.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
            dialog.setCanceledOnTouchOutside(false)
            dialog.setOnCancelListener { finish(null) }

            val cm = CookieManager.getInstance()
            cm.setAcceptCookie(true)
            cm.setAcceptThirdPartyCookies(web, true)
            web.settings.javaScriptEnabled = true
            web.settings.domStorageEnabled = true
            web.settings.loadWithOverviewMode = true
            web.settings.useWideViewPort = true
            web.webChromeClient = WebChromeClient()

            fun collectCookies(url: String): String {
                val merged = LinkedHashMap<String, String>()
                fun add(headerValue: String?) {
                    if (headerValue.isNullOrEmpty()) return
                    for (part in headerValue.split(";")) {
                        val p = part.trim()
                        val idx = p.indexOf('=')
                        if (idx > 0) {
                            merged[p.substring(0, idx).trim()] = p.substring(idx + 1).trim()
                        }
                    }
                }
                try {
                    add(cm.getCookie(url))
                } catch (_: Exception) {
                }
                try {
                    add(cm.getCookie("$baseUrl/webproxy/common/api"))
                } catch (_: Exception) {
                }
                try {
                    add(cm.getCookie("$baseUrl/"))
                } catch (_: Exception) {
                }
                try {
                    add(cm.getCookie("https://cloud.ruijienetworks.com"))
                } catch (_: Exception) {
                }
                return merged.entries.joinToString("; ") { "${it.key}=${it.value}" }
            }

            web.webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                    return false
                }

                override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                    super.onPageStarted(view, url, favicon)
                    progress.visibility = View.VISIBLE
                }

                override fun onPageFinished(view: WebView?, url: String?) {
                    super.onPageFinished(view, url)
                    progress.visibility = View.GONE
                    if (url == null || finished) return
                    val uri = Uri.parse(url)
                    val path = uri.path ?: ""
                    val onBaseHost = host.isNotEmpty() && uri.host == host
                    // The ticket callback lives under /webproxy/sso/ and the login form
                    // under /sso/. Only a normal portal page on the base host means the
                    // portal session has been created.
                    if (onBaseHost && !path.contains("/sso/") && !path.contains("/webproxy/sso")) {
                        view?.postDelayed({
                            if (finished) return@postDelayed
                            val cookies = collectCookies(url)
                            if (cookies.isNotEmpty()) {
                                val data = HashMap<String, Any?>()
                                data["cookies"] = cookies
                                data["url"] = url
                                finish(data)
                            }
                        }, 800)
                    }
                }

                override fun onReceivedError(view: WebView?, request: WebResourceRequest?, error: WebResourceError?) {
                    super.onReceivedError(view, request, error)
                    progress.visibility = View.GONE
                }
            }

            web.loadUrl(ssoUrl)
            dialog.show()
        }
    }

    private fun portalPost(
        baseUrlRaw: String,
        apiPath: String,
        envelope: String,
        cookies: String,
        result: MethodChannel.Result
    ) {
        Thread {
            val baseUrl = baseUrlRaw.trim().trimEnd('/')
            val cleanPath = if (apiPath.startsWith("/")) apiPath else "/$apiPath"
            val out = HashMap<String, Any?>()
            try {
                val conn = URL("$baseUrl/webproxy/common/api?$cleanPath").openConnection() as HttpURLConnection
                conn.requestMethod = "POST"
                conn.connectTimeout = 30000
                conn.readTimeout = 30000
                conn.doOutput = true
                conn.useCaches = false
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8")
                conn.setRequestProperty("Accept", "application/json")
                conn.setRequestProperty("Origin", baseUrl)
                conn.setRequestProperty("Referer", "$baseUrl/")
                conn.setRequestProperty(
                    "User-Agent",
                    "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
                )
                if (cookies.isNotEmpty()) conn.setRequestProperty("Cookie", cookies)
                val bytes = envelope.toByteArray(Charsets.UTF_8)
                conn.setFixedLengthStreamingMode(bytes.size)
                conn.outputStream.use { it.write(bytes) }
                val status = conn.responseCode
                val stream = if (status in 200..299) conn.inputStream else conn.errorStream
                val body = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
                out["http"] = status
                out["body"] = body
            } catch (e: Exception) {
                out["http"] = 0
                out["body"] = ""
                out["error"] = e.message ?: e.javaClass.simpleName
            }
            runOnUiThread { result.success(out) }
        }.start()
    }
}
