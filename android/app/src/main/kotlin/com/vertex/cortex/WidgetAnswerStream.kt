package com.vertex.cortex

import android.content.SharedPreferences
import java.util.Locale
import com.google.firebase.appcheck.FirebaseAppCheck
import com.google.firebase.auth.FirebaseAuth
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

private const val PROXY_URL = "https://sendmessage-o5h7dmtija-ew.a.run.app"

internal suspend fun streamAnswerFromFulcrum(
    question: String,
    prefs: SharedPreferences,
    isTurkish: Boolean,
    onChunk: (String) -> Unit
) {
    val savedModel = prefs.getString("flutter.cortex", "cortex/auto") ?: "cortex/auto"
    val modelId = if (savedModel in setOf("trash", "recycle", "delete", "bin")) {
        "cortex/auto"
    } else {
        savedModel
    }
    val langCode = prefs.getString("flutter.language_code", null)
        ?: Locale.getDefault().language
    val auth = FirebaseAuth.getInstance()
    var user = auth.currentUser
    if (user == null) {
        try {
            user = auth.signInAnonymously().await().user
        } catch (_: Exception) {
        }
    }
    val currentUser = user ?: throw IllegalStateException(
        if (isTurkish) "L\u00FCtfen \u00F6nce Cortex uygulamas\u0131n\u0131 bir kez a\u00E7\u0131n."
        else "Please open the Cortex app once to initialize your session."
    )

    val tokenResult = currentUser.getIdToken(false).await()
    val idToken = tokenResult.token ?: throw IllegalStateException(
        if (isTurkish) "Oturum do\u011Frulanamad\u0131." else "Authentication failed."
    )

    val appCheckToken = try {
        withContext(Dispatchers.IO) {
            withTimeout(8_000) {
                FirebaseAppCheck.getInstance().getAppCheckToken(false).await().token
            }
        }
    } catch (_: Exception) {
        null
    }

    withContext(Dispatchers.IO) {
        val url = URL(PROXY_URL)
        val conn = (url.openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            requestMethod = "POST"
            connectTimeout = 20_000
            readTimeout = 120_000
            doOutput = true
            doInput = true
            setRequestProperty("Authorization", "Bearer $idToken")
            if (!appCheckToken.isNullOrBlank()) {
                setRequestProperty("X-Firebase-AppCheck", appCheckToken)
            }
            setRequestProperty("Content-Type", "application/json; charset=UTF-8")
            setRequestProperty("Accept", "text/event-stream")
            setRequestProperty("Cache-Control", "no-cache")
        }

        try {
            val payload = JSONObject().apply {
                put("generationId", UUID.randomUUID().toString())
                put("model", modelId)
                put("stream", true)
                put("langCode", langCode)
                put(
                    "messages",
                    JSONArray().put(
                        JSONObject().apply {
                            put("role", "user")
                            put("content", question)
                        }
                    )
                )
            }

            conn.outputStream.use { os ->
                os.write(payload.toString().toByteArray(Charsets.UTF_8))
                os.flush()
            }

            val code = conn.responseCode
            if (code !in 200..299) {
                throw IllegalStateException(
                    if (isTurkish) "Sunucu yan\u0131t vermedi ($code)."
                    else "Server returned status $code."
                )
            }

            var currentEvent = ""
            BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { reader ->
                var line: String?
                while (reader.readLine().also { line = it } != null) {
                    val rawLine = line ?: continue
                    if (rawLine.startsWith("event: ")) {
                        currentEvent = rawLine.substring(7).trim()
                        continue
                    }
                    if (rawLine.startsWith("data: ")) {
                        val dataStr = rawLine.substring(6).trim()
                        if (dataStr.isEmpty() || dataStr == "[DONE]") continue

                        try {
                            val json = JSONObject(dataStr)
                            if (currentEvent == "error") {
                                val errMsg = json.optString("message").ifBlank {
                                    if (isTurkish) "\u0130stek tamamlanamad\u0131."
                                    else "Request could not be completed."
                                }
                                throw IllegalStateException(errMsg)
                            }

                            if (currentEvent in setOf("text_chunk", "text_delta", "message_delta", "")) {
                                val chunk = extractTextFromEvent(json)
                                if (!chunk.isNullOrEmpty()) {
                                    withContext(Dispatchers.Main) {
                                        onChunk(chunk)
                                    }
                                }
                            }
                        } catch (ie: IllegalStateException) {
                            throw ie
                        } catch (_: Exception) {
                            // Ignore non-text JSON lines
                        }
                    }
                }
            }
        } finally {
            conn.disconnect()
        }
    }
}

private fun extractTextFromEvent(json: JSONObject): String? {
    for (key in listOf("text", "content", "delta", "output_text", "message")) {
        val value = json.opt(key)
        if (value is String && value.isNotEmpty()) return value
        if (value is JSONObject) {
            val nested = extractTextFromEvent(value)
            if (!nested.isNullOrEmpty()) return nested
        }
    }
    val choices = json.optJSONArray("choices")
    if (choices != null && choices.length() > 0) {
        val first = choices.optJSONObject(0)
        if (first != null) {
            val nested = extractTextFromEvent(first)
            if (!nested.isNullOrEmpty()) return nested
        }
    }
    return null
}
