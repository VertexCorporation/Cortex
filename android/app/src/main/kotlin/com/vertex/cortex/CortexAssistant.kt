package com.vertex.cortex

import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import android.service.quicksettings.TileService
import android.service.voice.VoiceInteractionService
import android.service.voice.VoiceInteractionSession
import android.service.voice.VoiceInteractionSessionService
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class CortexTile : TileService() {
    @Suppress("DEPRECATION")
    override fun onClick() {
        super.onClick()
        unlockAndRun {
            val intent = SystemInbox.launch(this).setAction("com.vertex.cortex.ASK")
            if (Build.VERSION.SDK_INT >= 34) {
                startActivityAndCollapse(PendingIntent.getActivity(this, 0, intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            } else startActivityAndCollapse(intent)
        }
    }
}

class CortexAssistant : VoiceInteractionService()

class CortexSessionService : VoiceInteractionSessionService() {
    override fun onNewSession(args: Bundle?): VoiceInteractionSession = CortexSession(this)
}

private class CortexSession(context: Context) : VoiceInteractionSession(context) {
    private var screenshot: Bitmap? = null
    private var generation = 0
    private var visible = false
    private var screenButton: Button? = null
    private var hint: TextView? = null

    override fun onCreateContentView(): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.BOTTOM
        val pad = (20 * resources.displayMetrics.density).toInt()
        setPadding(pad, pad, pad, pad * 2)
        setBackgroundColor(0xAA000000.toInt())
        hint = TextView(context).also {
            it.setTextColor(android.graphics.Color.WHITE)
            it.setText(R.string.screen_unavailable)
            it.setPadding(0, pad, 0, pad)
            addView(it)
        }
        screenButton = Button(context).also {
            it.setText(R.string.ask_screen)
            it.isEnabled = false
            it.setOnClickListener { useScreen() }
            addView(it, -1, -2)
        }
        addView(Button(context).apply {
            setText(R.string.ask_cortex)
            setOnClickListener { open(null) }
        }, -1, -2)
        addView(Button(context).apply {
            setText(android.R.string.cancel)
            setOnClickListener { hide() }
        }, -1, -2)
    }

    override fun onShow(args: Bundle?, showFlags: Int) {
        super.onShow(args, showFlags)
        generation++
        visible = true
        resetScreen()
    }

    override fun onHandleScreenshot(screenshot: Bitmap?) {
        if (!visible) return
        this.screenshot = screenshot
        screenButton?.isEnabled = screenshot != null
        hint?.visibility = if (screenshot == null) View.VISIBLE else View.GONE
    }

    private fun useScreen() {
        val frame = screenshot ?: return
        screenButton?.isEnabled = false
        val current = generation
        SystemInbox.importImage(context, null, frame) { file ->
            if (!visible || generation != current) file?.delete()
            else if (file == null) resetScreen()
            else open(file)
        }
    }

    private fun open(file: java.io.File?) {
        SystemInbox.offer(image = file)
        context.startActivity(SystemInbox.launch(context))
        hide()
    }

    private fun resetScreen() {
        screenshot = null
        screenButton?.isEnabled = false
        hint?.visibility = View.VISIBLE
    }

    override fun onHide() {
        visible = false
        resetScreen()
        super.onHide()
    }
}
