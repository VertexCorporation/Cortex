package com.vertex.cortex

import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Route duplex speech only. Never change system volume or capture device. */
@Suppress("DEPRECATION")
class VoiceRoute(context: Context, messenger: BinaryMessenger) : AudioDeviceCallback() {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val channel = MethodChannel(messenger, "com.vertex.cortex/voice_audio")
    private var active = false
    private var selected = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "activate" -> {
                    if (!active) {
                        audio.registerAudioDeviceCallback(this, Handler(Looper.getMainLooper()))
                        active = true
                    }
                    refresh()
                }
                "deactivate" -> stop()
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
    }

    override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) = refresh()
    override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) = refresh()

    private fun refresh() {
        if (!active) return
        runCatching {
            val external = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any {
                it.type in setOf(
                    AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                    AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_HEADSET,
                    AudioDeviceInfo.TYPE_HEARING_AID, AudioDeviceInfo.TYPE_BLE_HEADSET,
                    AudioDeviceInfo.TYPE_BLE_SPEAKER, AudioDeviceInfo.TYPE_USB_ACCESSORY
                )
            }
            if (external) {
                releaseSelection()
            } else if (Build.VERSION.SDK_INT >= 31) {
                val speaker = audio.availableCommunicationDevices.firstOrNull {
                    it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
                }
                val current = audio.communicationDevice?.type
                if (speaker != null && (current == null || current == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE)) {
                    if (audio.setCommunicationDevice(speaker)) selected = true
                }
            } else if (!audio.isSpeakerphoneOn) {
                audio.isSpeakerphoneOn = true
                selected = true
            }
        }.onFailure { android.util.Log.w("VoiceRoute", "Unable to select speaker") }
    }

    private fun releaseSelection() {
        if (!selected) return
        if (Build.VERSION.SDK_INT >= 31) audio.clearCommunicationDevice()
        else audio.isSpeakerphoneOn = false
        selected = false
    }

    private fun stop() {
        if (!active) return
        active = false
        audio.unregisterAudioDeviceCallback(this)
        runCatching { releaseSelection() }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        stop()
    }
}
