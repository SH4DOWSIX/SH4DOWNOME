package io.github.sh4dowsix.sh4downome

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager

/**
 * Stops playback when something else needs the sound, as Android's music apps pause: a phone call,
 * another app that plays, or headphones or Bluetooth that are gone, so that the click never
 * suddenly comes out of the phone's speaker. Playback does not start again by itself.
 *
 * A new output, such as headphones plugged in, needs nothing here: the engine carries on in time
 * on it, as on Windows.
 */
class Interruptions(private val context: Context, private val stop: () -> Unit) {
    private val audio = context.getSystemService(AudioManager::class.java)

    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
        .setAudioAttributes(
            // What AAudio plays as, unless told otherwise.
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build(),
        )
        .setOnAudioFocusChangeListener { change -> if (endsPlayback(change)) stop() }
        .build()

    /** Android sends it before the sound moves to the speaker, so there is time to stop. */
    private val outputGone = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) stop()
        }
    }

    /** From Start. Stops at once if Android refuses the focus, as it does during a phone call. */
    fun listen() {
        context.registerReceiver(outputGone, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        if (!isGranted(audio.requestAudioFocus(focus))) stop()
    }

    /** At Stop, so that a paused music app may play again. */
    fun stopListening() {
        context.unregisterReceiver(outputGone)
        audio.abandonAudioFocusRequest(focus)
    }

    companion object {
        /**
         * Lost for good, as when another app plays, or for a while, as during a call. A short
         * sound, such as a notification, only makes Android play the clicks more quietly.
         */
        fun endsPlayback(focusChange: Int): Boolean =
            focusChange == AudioManager.AUDIOFOCUS_LOSS ||
                focusChange == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT

        fun isGranted(request: Int): Boolean = request == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }
}
