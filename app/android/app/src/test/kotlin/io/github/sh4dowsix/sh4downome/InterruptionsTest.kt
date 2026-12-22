package io.github.sh4dowsix.sh4downome

import android.media.AudioManager
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class InterruptionsTest {
    @Test
    fun anotherAppThatPlaysStopsPlayback() {
        assertTrue(Interruptions.endsPlayback(AudioManager.AUDIOFOCUS_LOSS))
    }

    @Test
    fun aPhoneCallStopsPlayback() {
        assertTrue(Interruptions.endsPlayback(AudioManager.AUDIOFOCUS_LOSS_TRANSIENT))
    }

    @Test
    fun aShortSoundOnlyMakesTheClicksQuieter() {
        assertFalse(Interruptions.endsPlayback(AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK))
    }

    @Test
    fun gettingTheFocusBackDoesNotStopPlayback() {
        assertFalse(Interruptions.endsPlayback(AudioManager.AUDIOFOCUS_GAIN))
    }

    @Test
    fun onlyAGrantedFocusLetsPlaybackGoOn() {
        assertTrue(Interruptions.isGranted(AudioManager.AUDIOFOCUS_REQUEST_GRANTED))
        assertFalse(Interruptions.isGranted(AudioManager.AUDIOFOCUS_REQUEST_FAILED))
        assertFalse(Interruptions.isGranted(AudioManager.AUDIOFOCUS_REQUEST_DELAYED))
    }
}
