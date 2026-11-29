package io.lysia.tingjian

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread
import kotlin.math.min
import kotlin.math.sqrt

class AudioCaptureService : Service() {
    companion object {
        const val EXTRA_MODE = "mode"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_RESULT_DATA = "resultData"
        private const val CHANNEL_ID = "lysia_capture"
        private const val NOTIFICATION_ID = 1001
        private const val TARGET_RATE = 8000
        private const val RING_SECONDS = 12
        private const val RING_CAPACITY = TARGET_RATE * RING_SECONDS

        private val lock = Any()
        private val ring = ShortArray(RING_CAPACITY)
        private var writePos = 0
        private var availableSamples = 0
        private var totalSequence: Long = 0
        private var currentLevel = 0.0
        private var isRunning = false
        private var activeDeviceName = ""
        private var lastError = ""

        fun resetState() {
            synchronized(lock) {
                ring.fill(0)
                writePos = 0
                availableSamples = 0
                totalSequence = 0
                currentLevel = 0.0
                isRunning = false
                activeDeviceName = ""
                lastError = ""
            }
        }

        fun statusMap(): Map<String, Any> = synchronized(lock) {
            mapOf(
                "running" to isRunning,
                "samples" to availableSamples,
                "level" to currentLevel,
                "error" to lastError,
                "device" to activeDeviceName,
                "sequence" to totalSequence,
            )
        }

        fun snapshotPcm(seconds: Int = 6): ByteArray = synchronized(lock) {
            val wanted = min(seconds * TARGET_RATE, availableSamples)
            if (wanted <= 0) return ByteArray(0)
            val bytes = ByteBuffer.allocate(wanted * 2).order(ByteOrder.LITTLE_ENDIAN)
            val start = (writePos - wanted + RING_CAPACITY) % RING_CAPACITY
            for (i in 0 until wanted) {
                bytes.putShort(ring[(start + i) % RING_CAPACITY])
            }
            bytes.array()
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaProjection: MediaProjection? = null
    private var projectionCallback: MediaProjection.Callback? = null
    private var audioRecord: AudioRecord? = null
    @Volatile
    private var capturing = false
    private var worker: Thread? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val mode = intent?.getStringExtra(EXTRA_MODE) ?: "mic"
        val usePlayback = mode == "playback" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        startForegroundNotification(usePlayback)

        stopInternal()
        resetState()

        try {
            if (usePlayback) {
                val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
                    ?: Activity.RESULT_CANCELED
                @Suppress("DEPRECATION")
                val data = intent?.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
                if (resultCode != Activity.RESULT_OK || data == null) {
                    throw IllegalStateException("未获得媒体内录授权")
                }
                val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                val projection = manager.getMediaProjection(resultCode, data)
                    ?: throw IllegalStateException("无法创建媒体投影会话")
                val callback = object : MediaProjection.Callback() {
                    override fun onStop() {
                        if (capturing) {
                            stopInternal()
                            synchronized(lock) {
                                isRunning = false
                                lastError = "媒体内录权限已被系统停止，请重新开启识曲"
                            }
                            stopSelf()
                        }
                    }
                }
                projection.registerCallback(callback, mainHandler)
                projectionCallback = callback
                mediaProjection = projection
                startCaptureLoop(playback = true)
            } else {
                startCaptureLoop(playback = false)
            }
        } catch (e: Throwable) {
            synchronized(lock) {
                isRunning = false
                lastError = e.message ?: "启动音频采集失败"
            }
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startForegroundNotification(playback: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "聆汐音频识别",
                    NotificationManager.IMPORTANCE_LOW,
                )
                manager.createNotificationChannel(channel)
            }
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("聆汐 · 自动识曲")
            .setContentText(if (playback) "正在监听系统媒体音频" else "正在监听麦克风音频")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val type = if (playback) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            startForeground(NOTIFICATION_ID, notification, type)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun openAudioRecord(playback: Boolean): Pair<AudioRecord, Int> {
        val rates = intArrayOf(16000, 44100, 48000, 8000)
        for (rate in rates) {
            val minBuf = AudioRecord.getMinBufferSize(
                rate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            if (minBuf <= 0) continue
            val bufSize = (minBuf * 2).coerceAtLeast(rate / 2 * 2)
            val record = if (playback && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val projection = mediaProjection ?: continue
                val config = AudioPlaybackCaptureConfiguration.Builder(projection)
                    .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                    .addMatchingUsage(AudioAttributes.USAGE_GAME)
                    .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                    .build()
                AudioRecord.Builder()
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(rate)
                            .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
                            .build(),
                    )
                    .setBufferSizeInBytes(bufSize)
                    .setAudioPlaybackCaptureConfig(config)
                    .build()
            } else {
                AudioRecord(
                    MediaRecorder.AudioSource.MIC,
                    rate,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufSize,
                )
            }
            if (record.state == AudioRecord.STATE_INITIALIZED) {
                return record to rate
            }
            record.release()
        }
        throw IllegalStateException(
            if (playback) "当前设备不支持媒体内录格式，请尝试切换为麦克风收音"
            else "无法初始化麦克风录音设备",
        )
    }

    private fun startCaptureLoop(playback: Boolean) {
        val (record, rate) = openAudioRecord(playback)
        audioRecord = record
        capturing = true
        synchronized(lock) {
            isRunning = true
            activeDeviceName = if (playback) "系统内录（媒体音频）" else "麦克风收音"
            lastError = ""
        }
        record.startRecording()

        worker = thread(start = true, name = "lysia-audio-capture") {
            val chunkSamples = (rate / 10).coerceAtLeast(512)
            val buffer = ShortArray(chunkSamples)
            var phase = 0.0
            val step = rate.toDouble() / TARGET_RATE.toDouble()

            try {
                while (capturing) {
                    val read = record.read(buffer, 0, buffer.size)
                    if (read <= 0) {
                        if (read < 0) {
                            throw IllegalStateException("音频采集读取异常 ($read)")
                        }
                        continue
                    }

                    var sumSq = 0.0
                    for (i in 0 until read) {
                        val norm = buffer[i] / 32768.0
                        sumSq += norm * norm
                    }
                    val rms = sqrt(sumSq / read)

                    synchronized(lock) {
                        currentLevel = rms
                        var pos = phase
                        while (pos < read) {
                            val idx = pos.toInt()
                            val frac = pos - idx
                            val nextIdx = min(idx + 1, read - 1)
                            val value = (buffer[idx] * (1.0 - frac) + buffer[nextIdx] * frac)
                                .toInt()
                                .coerceIn(-32768, 32767)
                                .toShort()

                            ring[writePos] = value
                            writePos = (writePos + 1) % RING_CAPACITY
                            if (availableSamples < RING_CAPACITY) {
                                availableSamples++
                            }
                            totalSequence++
                            pos += step
                        }
                        phase = pos - read
                    }
                }
            } catch (e: Throwable) {
                if (capturing) {
                    synchronized(lock) {
                        isRunning = false
                        lastError = e.message ?: "音频采集意外中断"
                    }
                }
            }
        }
    }

    private fun stopInternal() {
        capturing = false
        try {
            audioRecord?.stop()
        } catch (_: Throwable) {}
        try {
            worker?.join(600)
        } catch (_: Throwable) {}
        worker = null
        try {
            audioRecord?.release()
        } catch (_: Throwable) {}
        audioRecord = null
        val callback = projectionCallback
        projectionCallback = null
        if (callback != null) {
            try {
                mediaProjection?.unregisterCallback(callback)
            } catch (_: Throwable) {}
        }
        try {
            mediaProjection?.stop()
        } catch (_: Throwable) {}
        mediaProjection = null
        synchronized(lock) {
            isRunning = false
        }
    }

    override fun onDestroy() {
        stopInternal()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        super.onDestroy()
    }
}
