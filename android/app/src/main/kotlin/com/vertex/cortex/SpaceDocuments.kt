package com.vertex.cortex

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Keep only the read grant returned by the system document picker.
 * Never write, remove or resolve a content URI into a filesystem path.
 */
object SpaceDocuments {
    fun register(context: Context, messenger: BinaryMessenger) {
        val resolver = context.applicationContext.contentResolver
        val queue = messenger.makeBackgroundTaskQueue()
        MethodChannel(messenger, "com.vertex.cortex/space",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE, queue
        ).setMethodCallHandler { call, result ->
            val uri = (call.arguments as? String)?.let(Uri::parse)
            if (uri == null || uri.scheme != "content" || uri.authority.isNullOrBlank()) {
                result.success(false)
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "retain" -> {
                        resolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        result.success(true)
                    }
                    "exists" -> {
                        // Query metadata only. A Downloads row disappears even when
                        // the picker cache and the chat's private copy still exist.
                        val columns = arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                        val found = resolver.query(uri, columns, null, null, null)?.use {
                            it.moveToFirst()
                        }
                        result.success(found)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: SecurityException) {
                // Android revokes the grant when the source document is removed.
                result.success(false)
            } catch (_: java.io.FileNotFoundException) {
                result.success(false)
            } catch (_: Exception) {
                // An offline or restarting provider cannot confirm deletion.
                result.success(null)
            }
        }
    }
}
