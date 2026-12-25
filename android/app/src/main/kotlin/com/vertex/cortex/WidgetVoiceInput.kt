package com.vertex.cortex

import android.app.Activity
import android.content.Intent
import android.speech.RecognizerIntent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import kotlinx.coroutines.launch
import java.util.Locale

@Composable
internal fun rememberWidgetVoiceInput(
    isTurkish: Boolean,
    onRecognized: (String) -> Unit,
    onUnavailable: () -> Unit
): () -> Unit {
    val voiceLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.StartActivityForResult()
    ) { result ->
        if (result.resultCode == Activity.RESULT_OK) {
            val matches = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            val spoken = matches?.firstOrNull()
            if (!spoken.isNullOrBlank()) {
                onRecognized(spoken)
            }
        }
    }

    return {
        try {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                putExtra(
                    RecognizerIntent.EXTRA_PROMPT,
                    if (isTurkish) "Cortex'e sor..." else "Ask Cortex..."
                )
            }
            voiceLauncher.launch(intent)
        } catch (_: Exception) {
            onUnavailable()
        }
    }

}
