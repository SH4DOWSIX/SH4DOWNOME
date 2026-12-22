//! Gives the engine what Android's sound needs from Java.
//!
//! cpal asks Java about the sound system when it opens a stream, through the app's Java VM and
//! context, and panics if it was never given them.

use std::sync::Once;

use jni::errors::ThrowRuntimeExAndDefault;
use jni::objects::JObject;
use jni::{Env, EnvUnowned};

static GIVEN: Once = Once::new();

/// `MainActivity.giveEngineContext`, called with the application's context before Flutter starts.
/// Later calls, as when the activity opens again in the same process, change nothing.
#[allow(unsafe_code, reason = "Java finds the function by its name")]
#[unsafe(no_mangle)]
pub extern "system" fn Java_io_github_sh4dowsix_sh4downome_MainActivity_giveEngineContext<
    'caller,
>(
    mut env: EnvUnowned<'caller>,
    _activity: JObject<'caller>,
    context: JObject<'caller>,
) {
    env.with_env(|env| -> jni::errors::Result<()> {
        let mut given = Ok(());
        GIVEN.call_once(|| given = give(env, &context));
        given
    })
    // Without them the app could not play, so it stops at once with the reason.
    .resolve::<ThrowRuntimeExAndDefault>();
}

fn give(env: &Env<'_>, context: &JObject<'_>) -> jni::errors::Result<()> {
    let vm = env.get_java_vm()?;
    let context = env.new_global_ref(context)?;
    #[allow(unsafe_code, reason = "ndk_context keeps raw pointers")]
    // SAFETY: The VM lives as long as the process. The global reference is never deleted, so the
    // context stays valid for as long as cpal can use it. `GIVEN` makes this run once, as
    // ndk_context requires.
    unsafe {
        ndk_context::initialize_android_context(vm.get_raw().cast(), context.into_raw().cast());
    }
    Ok(())
}
