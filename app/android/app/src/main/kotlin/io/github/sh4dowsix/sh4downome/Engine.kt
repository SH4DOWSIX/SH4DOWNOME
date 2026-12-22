package io.github.sh4dowsix.sh4downome

import android.content.Context

/** The playback engine, for what Android asks of it directly. Dart reaches it through the bridge. */
object Engine {
    init {
        System.loadLibrary("sh4downome_bridge")
    }

    /** Before Flutter starts, because the engine needs the context as soon as it plays. */
    external fun giveContext(context: Context)

    /** Stops with a short fade. */
    external fun stop()

    /** Fades out and lets go of the sound card. Takes a moment, so not on the main thread. */
    external fun close()

    /**
     * How well the sound card was kept supplied since the last time this was asked, one
     * `name=value` on each line, for `cargo xtask phone proof`.
     */
    external fun checkup(): String
}
