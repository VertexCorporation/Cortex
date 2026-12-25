package com.vertex.cortex

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.graphics.Color
import com.google.firebase.FirebaseApp
import com.google.firebase.appcheck.FirebaseAppCheck
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory

// Keep the widget entry point private. External callers can supply only a draft.
class CortexSelectionActivity : CortexWidgetAskActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        val selection = if (intent.action == Intent.ACTION_PROCESS_TEXT && intent.type == "text/plain") {
            intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString().orEmpty()
        } else ""
        intent = Intent()
        initialDraft = selection
        super.onCreate(savedInstanceState)
        if (selection.isBlank()) finish()
    }
}

open class CortexWidgetAskActivity : ComponentActivity() {
    protected var initialDraft = ""


    companion object {
        const val EXTRA_WIDGET_PROMPT = "extra_widget_prompt"
        const val EXTRA_WIDGET_ANSWER = "extra_widget_answer"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        try {
            FirebaseApp.initializeApp(this)
            FirebaseAppCheck.getInstance().installAppCheckProviderFactory(
                if ((applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
                    DebugAppCheckProviderFactory.getInstance()
                } else {
                    PlayIntegrityAppCheckProviderFactory.getInstance()
                }
            )
        } catch (_: Exception) {
        }

        val startVoice = intent?.getBooleanExtra(
            CortexAppWidgetProvider.EXTRA_START_VOICE,
            false
        ) ?: false

        setContent {
            MaterialTheme(
                colorScheme = darkColorScheme(
                    primary = Color.White,
                    background = Color.Transparent,
                    surface = Color(0xFF161618),
                    onSurface = Color.White
                )
            ) {
                QuickAskOverlayScreen(
                    initialDraft = initialDraft,
                    initialStartVoice = startVoice,
                    onDismiss = { finish() },
                    onOpenInApp = { question, answer ->
                        val launchIntent = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                            putExtra(EXTRA_WIDGET_PROMPT, question)
                            putExtra(EXTRA_WIDGET_ANSWER, answer)
                        }
                        startActivity(launchIntent)
                        finish()
                    }
                )
            }
        }
    }
}
