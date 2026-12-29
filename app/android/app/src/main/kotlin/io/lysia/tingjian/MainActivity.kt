package io.lysia.tingjian

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "tingjian/native"
        private const val REQ_AUDIO_PERMISSION = 2001
        private const val REQ_MEDIA_PROJECTION = 2002
        private const val REQ_PICK_AUDIO = 2003
        private const val NOTIFY_CHANNEL_ID = "lysia_result"
        private const val LX_PACKAGE = "cn.toside.music.mobile"
        private val ALLOWED_MUSIC_SCHEMES = listOf(
            "orpheus://",
            "orpheuswidget://",
            "qqmusic://",
            "music://",
            "kwplayer://",
            "kuwo://",
            "kugou://",
            "kugouurl://",
            "luna://",
            "qishui://",
        )
    }

    private val decodeExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingStartResult: MethodChannel.Result? = null
    private var pendingStartMode: String = "playback"
    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "dataDir" -> result.success(applicationContext.filesDir.absolutePath)
                "devices" -> {
                    val list = mutableListOf<Map<String, String>>()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        list.add(mapOf("id" to "playback", "name" to "系统内录（Android 10+ 媒体音频）"))
                    }
                    list.add(mapOf("id" to "mic", "name" to "麦克风收音"))
                    result.success(list)
                }
                "captureStart" -> {
                    val requested = call.arguments as? String ?: ""
                    val mode = when {
                        requested == "mic" -> "mic"
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> "playback"
                        else -> "mic"
                    }
                    startCaptureFlow(mode, result)
                }
                "captureStop" -> {
                    stopService(Intent(this, AudioCaptureService::class.java))
                    AudioCaptureService.resetState()
                    result.success(null)
                }
                "captureStatus" -> result.success(AudioCaptureService.statusMap())
                "snapshot" -> result.success(AudioCaptureService.snapshotPcm(6))
                "setListening" -> result.success(null)
                "notify" -> {
                    val text = call.arguments as? String
                    if (!text.isNullOrBlank()) {
                        postSongNotification(text)
                    }
                    result.success(null)
                }
                "openUrl" -> {
                    val url = call.arguments as? String
                    if (url != null && url.startsWith("https://")) {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(null)
                        } catch (_: Throwable) {
                            result.error("OPEN_FAILED", "无法打开浏览器", null)
                        }
                    } else {
                        result.error("URL", "仅支持 HTTPS 链接", null)
                    }
                }
                "launchExternal" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.error("ARGS", "缺少跳转参数", null)
                    } else {
                        val schemeUris = (args["schemeUris"] as? List<*>)
                            ?.mapNotNull { it as? String }
                            .orEmpty()
                        val webUrl = args["webUrl"] as? String ?: ""
                        var launched = false
                        for (uri in schemeUris) {
                            val lower = uri.lowercase()
                            if (ALLOWED_MUSIC_SCHEMES.none { lower.startsWith(it) }) continue
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri))
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                if (intent.resolveActivity(packageManager) != null) {
                                    startActivity(intent)
                                    result.success(mapOf("mode" to "scheme", "uri" to uri))
                                    launched = true
                                    break
                                }
                            } catch (_: Throwable) {
                                // Try the next candidate scheme before web fallback.
                            }
                        }
                        if (!launched) {
                            if (webUrl.startsWith("https://")) {
                                try {
                                    val webIntent = Intent(Intent.ACTION_VIEW, Uri.parse(webUrl))
                                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    startActivity(webIntent)
                                    result.success(mapOf("mode" to "web", "uri" to webUrl))
                                } catch (_: Throwable) {
                                    result.error("OPEN_FAILED", "无法打开目标应用或浏览器", null)
                                }
                            } else {
                                result.error("OPEN_FAILED", "未检测到目标应用，且无有效网页链接", null)
                            }
                        }
                    }
                }
                "lxCheck" -> result.success(mapOf(
                    "schemeRegistered" to isLxMusicInstalled(),
                    "detectedPath" to "",
                ))
                "chooseLxExecutable" -> result.success(null)
                "lxLaunch" -> {
                    val args = call.arguments as? Map<*, *>
                    val uri = args?.get("uri") as? String
                    if (uri == null || !uri.startsWith("lxmusic://")) {
                        result.error("URL", "仅支持 lxmusic:// 协议链接", null)
                    } else {
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(null)
                        } catch (_: ActivityNotFoundException) {
                            result.error("LX_NOT_FOUND", "未检测到洛雪音乐安卓版，请确认已安装 (v1.6.0+)", null)
                        } catch (_: Throwable) {
                            result.error("LX_OPEN_FAILED", "无法唤醒洛雪音乐安卓版", null)
                        }
                    }
                }
                "chooseAudio" -> {
                    if (pendingPickResult != null) {
                        result.error("BUSY", "文件选择窗口已打开", null)
                    } else {
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_PICK_AUDIO)
                    }
                }
                "decodeAudio" -> {
                    val pathOrUri = call.arguments as? String
                    if (pathOrUri.isNullOrBlank()) {
                        result.error("ARGS", "缺少音频路径", null)
                    } else {
                        decodeExecutor.execute {
                            try {
                                val pcm = AudioDecoder.decode(applicationContext, pathOrUri)
                                mainHandler.post { result.success(pcm) }
                            } catch (e: Throwable) {
                                mainHandler.post {
                                    result.error("DECODE", e.message ?: "音频解码失败", null)
                                }
                            }
                        }
                    }
                }
                "quit" -> {
                    stopService(Intent(this, AudioCaptureService::class.java))
                    finish()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startCaptureFlow(mode: String, result: MethodChannel.Result) {
        if (pendingStartResult != null) {
            result.error("BUSY", "正在请求采集权限", null)
            return
        }
        val needsPerm = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED
        if (needsPerm) {
            pendingStartResult = result
            pendingStartMode = mode
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), REQ_AUDIO_PERMISSION)
            return
        }
        continueCaptureFlow(mode, result)
    }

    private fun continueCaptureFlow(mode: String, result: MethodChannel.Result) {
        if (mode == "playback" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            pendingStartResult = result
            pendingStartMode = mode
            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val captureIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                manager.createScreenCaptureIntent(
                    MediaProjectionConfig.createConfigForDefaultDisplay(),
                )
            } else {
                manager.createScreenCaptureIntent()
            }
            @Suppress("DEPRECATION")
            startActivityForResult(captureIntent, REQ_MEDIA_PROJECTION)
        } else {
            val intent = Intent(this, AudioCaptureService::class.java).apply {
                putExtra(AudioCaptureService.EXTRA_MODE, "mic")
            }
            ContextCompat.startForegroundService(this, intent)
            result.success(null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_AUDIO_PERMISSION) {
            val pending = pendingStartResult ?: return
            pendingStartResult = null
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                continueCaptureFlow(pendingStartMode, pending)
            } else {
                pending.error("PERMISSION", "未授予录音权限，无法采集音频", null)
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_MEDIA_PROJECTION -> {
                val pending = pendingStartResult ?: return
                pendingStartResult = null
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val intent = Intent(this, AudioCaptureService::class.java).apply {
                        putExtra(AudioCaptureService.EXTRA_MODE, "playback")
                        putExtra(AudioCaptureService.EXTRA_RESULT_CODE, resultCode)
                        putExtra(AudioCaptureService.EXTRA_RESULT_DATA, data)
                    }
                    ContextCompat.startForegroundService(this, intent)
                    pending.success(null)
                } else {
                    pending.error("PERMISSION", "未允许媒体音频内录，可在设置中改用麦克风收音", null)
                }
            }
            REQ_PICK_AUDIO -> {
                val pending = pendingPickResult ?: return
                pendingPickResult = null
                if (resultCode == Activity.RESULT_OK && data?.data != null) {
                    pending.success(data.data.toString())
                } else {
                    pending.success(null)
                }
            }
        }
    }

    private fun isLxMusicInstalled(): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("lxmusic://music/searchPlay"))
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                intent,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
        }
        if (resolved.isNotEmpty()) return true
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(LX_PACKAGE, PackageManager.PackageInfoFlags.of(0L))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(LX_PACKAGE, 0)
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun postSongNotification(raw: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(NOTIFY_CHANNEL_ID) == null
        ) {
            manager.createNotificationChannel(
                NotificationChannel(NOTIFY_CHANNEL_ID, "识曲结果通知", NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        val parts = raw.split("\n", limit = 2)
        val title = parts.firstOrNull().orEmpty()
        val body = parts.getOrNull(1).orEmpty()
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, NOTIFY_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("聆汐 · 识别到歌曲")
            .setContentText(if (body.isNotEmpty()) "$title · $body" else title)
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setAutoCancel(true)
            .build()
        manager.notify(2001, notification)
    }

    override fun onDestroy() {
        decodeExecutor.shutdownNow()
        super.onDestroy()
    }
}
