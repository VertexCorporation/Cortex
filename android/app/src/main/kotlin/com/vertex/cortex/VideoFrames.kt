package com.vertex.cortex

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.media.MediaMetadataRetriever
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.FileOutputStream

// Bound both the number and dimensions of decoded frames. Keep decoding off the UI thread.
internal fun registerVideoFrames(messenger: BinaryMessenger) {
    MethodChannel(messenger, "com.vertex.cortex/frames", StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
        if (call.method != "sample") {
            result.notImplemented()
            return@setMethodCallHandler
        }
        val reader = MediaMetadataRetriever()
        var sheet: Bitmap? = null
        try {
            val source = File(requireNotNull(call.argument<String>("source")))
            val output = File(requireNotNull(call.argument<String>("output")))
            require(source.isFile && !output.exists())
            reader.setDataSource(source.absolutePath)
            fun meta(key: Int) = reader.extractMetadata(key)?.toLongOrNull() ?: 0L
            val length = meta(MediaMetadataRetriever.METADATA_KEY_DURATION)
            require(length > 0)
            val width = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            require(width > 0 && height > 0 && width * height <= 33554432L)
            val image = Bitmap.createBitmap(1024, 1152, Bitmap.Config.ARGB_8888)
            sheet = image
            val canvas = Canvas(image)
            canvas.drawColor(Color.BLACK)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            for (i in 0..5) {
                val ms = length * (2 * i + 1) / 12
                val mode = MediaMetadataRetriever.OPTION_CLOSEST
                val frame = if (Build.VERSION.SDK_INT >= 27) {
                    reader.getScaledFrameAtTime(ms * 1000, mode, 512, 344)
                } else {
                    require(width * height <= 4096000L)
                    reader.getFrameAtTime(ms * 1000, mode)
                } ?: error("Frame unavailable")
                try {
                    val scale = minOf(512f / frame.width, 344f / frame.height)
                    val w = frame.width * scale
                    val h = frame.height * scale
                    val x = (i % 2) * 512f + (512 - w) / 2
                    val y = (i / 2) * 384f + (344 - h) / 2
                    canvas.drawBitmap(frame, null, RectF(x, y, x + w, y + h), paint)
                    paint.color = Color.WHITE
                    paint.textSize = 24f
                    canvas.drawText((ms / 1000.0).toString() + " s", (i % 2) * 512f + 12, (i / 2) * 384f + 372, paint)
                } finally {
                    frame.recycle()
                }
            }
            FileOutputStream(output).use { check(image.compress(Bitmap.CompressFormat.JPEG, 88, it)) }
            result.success(null)
        } catch (_: Exception) {
            result.error("video_decode", "Unable to sample video", null)
        } finally {
            sheet?.recycle()
            runCatching { reader.release() }
        }
    }
}
