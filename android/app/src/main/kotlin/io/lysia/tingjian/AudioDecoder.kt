package io.lysia.tingjian

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.min

object AudioDecoder {
    private const val TARGET_RATE = 8000
    private const val MAX_FILE_BYTES = 100L * 1024L * 1024L

    fun decode(context: Context, pathOrUri: String): ByteArray {
        checkSize(context, pathOrUri)
        val extractor = MediaExtractor()
        try {
            if (pathOrUri.startsWith("content://")) {
                extractor.setDataSource(context, Uri.parse(pathOrUri), null)
            } else {
                extractor.setDataSource(pathOrUri)
            }
            var trackIndex = -1
            var trackFormat: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    trackIndex = i
                    trackFormat = fmt
                    break
                }
            }
            if (trackIndex < 0 || trackFormat == null) {
                throw IllegalArgumentException("未在文件中找到音频轨")
            }
            extractor.selectTrack(trackIndex)

            val mime = trackFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalArgumentException("无法识别音频编码")
            val durationUs = if (trackFormat.containsKey(MediaFormat.KEY_DURATION)) {
                trackFormat.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }
            if (durationUs > 8_000_000L) {
                extractor.seekTo(durationUs / 2 - 4_000_000L, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            }

            val codec = MediaCodec.createDecoderByType(mime)
            try {
                codec.configure(trackFormat, null, null, 0)
                codec.start()

                var sampleRate = if (trackFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                    trackFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                } else {
                    44100
                }
                var channels = if (trackFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                    trackFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
                } else {
                    1
                }
                var pcmEncoding = if (trackFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                    trackFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
                } else {
                    AudioFormat.ENCODING_PCM_16BIT
                }

                val collected = ArrayList<Float>(sampleRate * 8)
                val maxSourceFrames = sampleRate * 7
                val info = MediaCodec.BufferInfo()
                var sawInputEos = false
                var sawOutputEos = false

                while (!sawOutputEos && collected.size < maxSourceFrames) {
                    if (!sawInputEos) {
                        val inIdx = codec.dequeueInputBuffer(10_000)
                        if (inIdx >= 0) {
                            val inBuf = codec.getInputBuffer(inIdx)
                            val sampleSize = if (inBuf != null) extractor.readSampleData(inBuf, 0) else -1
                            if (sampleSize < 0) {
                                codec.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                sawInputEos = true
                            } else {
                                codec.queueInputBuffer(inIdx, 0, sampleSize, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }

                    val outIdx = codec.dequeueOutputBuffer(info, 10_000)
                    when {
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            val outFmt = codec.outputFormat
                            if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                                channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            }
                        }
                        outIdx >= 0 -> {
                            val outBuf = codec.getOutputBuffer(outIdx)
                            if (outBuf != null && info.size > 0) {
                                outBuf.position(info.offset)
                                outBuf.limit(info.offset + info.size)
                                appendMonoSamples(outBuf, channels, pcmEncoding, collected)
                            }
                            codec.releaseOutputBuffer(outIdx, false)
                            if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                sawOutputEos = true
                            }
                        }
                    }
                }

                return resampleToTarget(collected, sampleRate)
            } finally {
                try {
                    codec.stop()
                } catch (_: Throwable) {}
                codec.release()
            }
        } finally {
            extractor.release()
        }
    }

    private fun checkSize(context: Context, pathOrUri: String) {
        if (pathOrUri.startsWith("content://")) {
            context.contentResolver.query(
                Uri.parse(pathOrUri),
                arrayOf(OpenableColumns.SIZE),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (idx >= 0 && !cursor.isNull(idx)) {
                        val size = cursor.getLong(idx)
                        if (size > MAX_FILE_BYTES) {
                            throw IllegalArgumentException("请选择小于 100 MB 的音频文件")
                        }
                    }
                }
            }
        } else {
            val file = File(pathOrUri)
            if (!file.exists()) throw IllegalArgumentException("找不到所选音频文件")
            if (file.length() > MAX_FILE_BYTES) {
                throw IllegalArgumentException("请选择小于 100 MB 的音频文件")
            }
        }
    }

    private fun appendMonoSamples(
        buf: ByteBuffer,
        channels: Int,
        pcmEncoding: Int,
        out: ArrayList<Float>,
    ) {
        val ordered = buf.slice().order(ByteOrder.LITTLE_ENDIAN)
        if (pcmEncoding == AudioFormat.ENCODING_PCM_FLOAT) {
            val floats = ordered.asFloatBuffer()
            while (floats.remaining() >= channels) {
                var sum = 0f
                for (c in 0 until channels) {
                    sum += floats.get()
                }
                out.add((sum / channels).coerceIn(-1f, 1f))
            }
        } else {
            val shorts = ordered.asShortBuffer()
            while (shorts.remaining() >= channels) {
                var sum = 0f
                for (c in 0 until channels) {
                    sum += shorts.get() / 32768f
                }
                out.add((sum / channels).coerceIn(-1f, 1f))
            }
        }
    }

    private fun resampleToTarget(samples: List<Float>, sourceRate: Int): ByteArray {
        if (samples.isEmpty() || sourceRate <= 0) {
            throw IllegalArgumentException("音频内容为空或无法解码")
        }
        val outCount = ((samples.size.toLong() * TARGET_RATE) / sourceRate).toInt()
        if (outCount < TARGET_RATE * 3) {
            throw IllegalArgumentException("音频有效时长不足 3 秒")
        }
        val finalCount = min(outCount, TARGET_RATE * 6)
        val srcOffset = if (outCount > finalCount) {
            ((outCount - finalCount) / 2.0) * (sourceRate.toDouble() / TARGET_RATE)
        } else {
            0.0
        }
        val ratio = sourceRate.toDouble() / TARGET_RATE
        val out = ByteBuffer.allocate(finalCount * 2).order(ByteOrder.LITTLE_ENDIAN)
        for (i in 0 until finalCount) {
            val pos = srcOffset + i * ratio
            val low = pos.toInt().coerceIn(0, samples.size - 1)
            val high = min(low + 1, samples.size - 1)
            val frac = (pos - low).toFloat()
            val v = samples[low] * (1f - frac) + samples[high] * frac
            val s = (v.coerceIn(-1f, 1f) * 32767f).toInt().coerceIn(-32768, 32767).toShort()
            out.putShort(s)
        }
        return out.array()
    }
}
