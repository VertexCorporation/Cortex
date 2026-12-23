package com.vertex.cortex

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

// Only draft data crosses this channel. An exported Intent can never select a
// conversation, supply a local file path or request an automatic send.
internal object SystemInbox {
    private val queue = ArrayDeque<Map<String, String>>()
    private var channel: MethodChannel? = null
    private var owner: BinaryMessenger? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun bind(messenger: BinaryMessenger) {
        owner = messenger
        channel = MethodChannel(messenger, "com.vertex.cortex/actions").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") result.success(queue.removeFirstOrNull())
                else result.notImplemented()
            }
        }
    }

    fun unbind(messenger: BinaryMessenger) {
        if (owner !== messenger) return
        channel?.setMethodCallHandler(null)
        channel = null
        owner = null
    }

    fun launch(context: Context) = Intent(context, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
            Intent.FLAG_ACTIVITY_SINGLE_TOP)

    fun offer(text: String = "", image: File? = null, importFailed: Boolean = false) {
        if (queue.size >= 8) queue.removeFirst()["image"]?.let { File(it).delete() }
        queue.addLast(buildMap {
            if (importFailed) put("error", "import")
            put("text", text.take(32000))
            if (image != null) put("image", image.absolutePath)
        })
        channel?.invokeMethod("available", null)
    }

    fun importImage(context: Context, uri: Uri?, screenshot: Bitmap?, done: (File?) -> Unit) {
        val app = context.applicationContext
        worker.execute {
            val image = runCatching {
                val dir = File(app.cacheDir, "cortex-imports").apply { mkdirs() }
                dir.listFiles()?.filter { System.currentTimeMillis() - it.lastModified() > 86400000L }
                    ?.forEach { it.delete() }
                val out = File.createTempFile("screen-", ".jpg", dir)
                try {
                    val bitmap = screenshot ?: readImage(app, requireNotNull(uri), dir)
                    val scale = minOf(1f, 2560f / maxOf(bitmap.width, bitmap.height))
                    val scaled = Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).toInt().coerceAtLeast(1),
                        (bitmap.height * scale).toInt().coerceAtLeast(1), true)
                    out.outputStream().use { check(scaled.compress(Bitmap.CompressFormat.JPEG, 92, it)) }
                    out
                } catch (failure: Throwable) {
                    out.delete()
                    throw failure
                }
            }.getOrNull()
            main.post { done(image) }
        }
    }

    private fun readImage(context: Context, uri: Uri, dir: File): Bitmap {
        require(uri.scheme == "content")
        val authority = requireNotNull(uri.authority)
        require(authority.substringAfterLast('@') != "settings")
        require(context.packageManager.resolveContentProvider(authority, 0)?.packageName != context.packageName)
        val temp = File.createTempFile("incoming-", ".tmp", dir)
        try {
            requireNotNull(context.contentResolver.openInputStream(uri)).use { input ->
                temp.outputStream().use { output ->
                    val buffer = ByteArray(65536)
                    var total = 0
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        total += count
                        require(total <= 20 * 1024 * 1024)
                        output.write(buffer, 0, count)
                    }
                }
            }
            val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(temp.path, options)
            require(options.outWidth in 1..32768 && options.outHeight in 1..32768)
            options.inJustDecodeBounds = false
            options.inSampleSize = 1
            while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 3072) {
                options.inSampleSize *= 2
            }
            return requireNotNull(BitmapFactory.decodeFile(temp.path, options))
        } finally {
            temp.delete()
        }
    }
}

class AskCortexActivity : Activity() {
    @Suppress("DEPRECATION")
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val action = intent.action
        val key = when (action) {
            Intent.ACTION_ASSIST -> return open("")
            Intent.ACTION_SEND -> Intent.EXTRA_TEXT
            else -> return finish()
        }
        val text = intent.getCharSequenceExtra(key)?.toString().orEmpty()
        if (action == Intent.ACTION_SEND && intent.type?.startsWith("image/") == true) {
            val uri = (intent.getParcelableExtra<android.os.Parcelable>(Intent.EXTRA_STREAM) as? Uri)
                ?: intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
            SystemInbox.importImage(this, uri, null) { file ->
                if (isDestroyed || isFinishing) file?.delete()
                else if (file != null) open(text, file)
                else {
                    SystemInbox.offer(importFailed = true)
                    startActivity(SystemInbox.launch(this))
                    finish()
                }
            }
        } else if (text.isNotBlank()) open(text) else finish()
    }

    private fun open(text: String, file: File? = null) {
        SystemInbox.offer(text, file)
        startActivity(SystemInbox.launch(this))
        finish()
    }
}
