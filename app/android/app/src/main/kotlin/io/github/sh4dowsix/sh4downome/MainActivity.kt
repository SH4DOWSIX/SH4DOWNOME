package io.github.sh4dowsix.sh4downome

import android.content.Context
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Before Flutter starts, because the engine needs them as soon as it plays.
        System.loadLibrary("sh4downome_bridge")
        giveEngineContext(applicationContext)
        super.onCreate(savedInstanceState)
    }

    // Where pieces and settings are kept, as Windows keeps them in APPDATA.
    override fun getDartEntrypointArgs(): List<String> = listOf(filesDir.path)

    private external fun giveEngineContext(context: Context)
}
