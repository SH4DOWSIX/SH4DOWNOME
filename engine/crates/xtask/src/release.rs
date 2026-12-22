//! Builds the files of a release: a zip for Windows, and an APK signed with the release key.

use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use crate::commands::{BUILD_ANDROID_APP, BUILD_APP, Outcome, flutter, project_dir, run};

/// Names the release key's `key.properties`, for Gradle. Without it, the APK has the debug key.
const SIGNING: &str = "SH4DOWNOME_SIGNING";

/// Where the release key is kept on the owner's computer, in the user's own folder.
const KEY_ON_THIS_COMPUTER: &str = ".sh4downome-signing/key.properties";

/// What `apksigner` says of an APK signed with the debug key.
const DEBUG_SIGNER: &str = "CN=Android Debug";

/// Builds every file for this version into `build/release`. With a tag, such as GitHub's for the
/// release, it has to be this version's.
pub fn build(tag: Option<&str>) -> Outcome {
    let version = app_version()?;
    if let Some(tag) = tag
        && tag != format!("v{version}")
    {
        return Err(format!(
            "the tag {tag} is not v{version}, the version in app/pubspec.yaml"
        ));
    }
    let key = release_key()?;
    let out = project_dir().join("build/release");
    if out.exists() {
        fs::remove_dir_all(&out)
            .map_err(|error| format!("could not empty {}: {error}", out.display()))?;
    }
    fs::create_dir_all(&out)
        .map_err(|error| format!("could not make {}: {error}", out.display()))?;

    run(&mut flutter(BUILD_APP))?;
    let zip = out.join(format!("SH4DOWNOME-{version}-Windows.zip"));
    zip_windows_app(&zip)?;

    run(flutter(BUILD_ANDROID_APP).env(SIGNING, &key))?;
    let apk = out.join(format!("SH4DOWNOME-{version}-Android.apk"));
    let built = project_dir().join("app/build/app/outputs/flutter-apk/app-release.apk");
    fs::copy(&built, &apk)
        .map_err(|error| format!("could not copy {}: {error}", built.display()))?;
    check_signed_for_release(&apk)?;

    println!("\nRelease {version} is in {}:", out.display());
    for file in [&zip, &apk] {
        println!(
            "  {}",
            file.file_name().unwrap_or_default().to_string_lossy()
        );
    }
    Ok(())
}

/// The version in `app/pubspec.yaml`, without Android's version code: `5.0.0` of `5.0.0+1`.
fn app_version() -> Result<String, String> {
    let pubspec = project_dir().join("app/pubspec.yaml");
    let text = fs::read_to_string(&pubspec)
        .map_err(|error| format!("could not read {}: {error}", pubspec.display()))?;
    version_in(&text).ok_or_else(|| format!("{} has no version", pubspec.display()))
}

fn version_in(pubspec: &str) -> Option<String> {
    let line = pubspec
        .lines()
        .find_map(|line| line.strip_prefix("version:"))?;
    let version = line.trim().split('+').next()?;
    (!version.is_empty()).then(|| version.to_owned())
}

/// The `key.properties` that the variable names, or else the one on the owner's computer.
fn release_key() -> Result<PathBuf, String> {
    let key = env::var_os(SIGNING).map_or_else(
        || PathBuf::from(env::var_os("USERPROFILE").unwrap_or_default()).join(KEY_ON_THIS_COMPUTER),
        PathBuf::from,
    );
    if key.is_file() {
        Ok(key)
    } else {
        Err(format!(
            "there is no release key at {}. Set {SIGNING} to the path of its key.properties",
            key.display()
        ))
    }
}

/// Everything the Windows app needs, in a folder named after it. Windows' own `tar` makes zips,
/// but cannot rename a folder, so the app is copied into one with the right name first.
fn zip_windows_app(zip: &Path) -> Outcome {
    let out = zip.parent().unwrap_or(Path::new("."));
    let folder = out.join(APP_FOLDER);
    copy_folder(
        &project_dir().join("app/build/windows/x64/runner/Release"),
        &folder,
    )?;
    let tar = PathBuf::from(env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into()))
        .join("System32\\tar.exe");
    let zipped = run(Command::new(tar)
        .args(["-a", "-cf"])
        .arg(zip)
        .arg("-C")
        .arg(out)
        .arg(APP_FOLDER));
    fs::remove_dir_all(&folder)
        .map_err(|error| format!("could not remove {}: {error}", folder.display()))?;
    zipped
}

/// The folder that the zip holds.
const APP_FOLDER: &str = "SH4DOWNOME";

fn copy_folder(from: &Path, to: &Path) -> Outcome {
    let failed = |error: std::io::Error| format!("could not copy {}: {error}", from.display());
    fs::create_dir_all(to).map_err(failed)?;
    for entry in fs::read_dir(from).map_err(failed)? {
        let entry = entry.map_err(failed)?;
        let target = to.join(entry.file_name());
        if entry.file_type().map_err(failed)?.is_dir() {
            copy_folder(&entry.path(), &target)?;
        } else {
            fs::copy(entry.path(), &target).map_err(failed)?;
        }
    }
    Ok(())
}

/// Makes sure that the APK was signed with the release key, and not the debug key.
fn check_signed_for_release(apk: &Path) -> Outcome {
    let apksigner = apksigner()?;
    let output = Command::new(&apksigner)
        .args(["verify", "--print-certs"])
        .arg(apk)
        .output()
        .map_err(|error| format!("could not start {}: {error}", apksigner.display()))?;
    let printed = String::from_utf8_lossy(&output.stdout);
    if !output.status.success() {
        return Err(format!(
            "the signature of {} is not valid: {printed}{}",
            apk.display(),
            String::from_utf8_lossy(&output.stderr)
        ));
    }
    if printed.contains(DEBUG_SIGNER) {
        return Err(format!("{} has the debug key", apk.display()));
    }
    println!("\n{printed}");
    Ok(())
}

/// The newest `apksigner` of the Android SDK. `.cargo/config.toml` says where the SDK is.
fn apksigner() -> Result<PathBuf, String> {
    let tools = PathBuf::from(env::var_os("ANDROID_HOME").unwrap_or_default()).join("build-tools");
    let newest = fs::read_dir(&tools)
        .map_err(|error| format!("could not read {}: {error}", tools.display()))?
        .filter_map(Result::ok)
        .map(|entry| entry.path())
        .max_by_key(|path| version_numbers(path))
        .ok_or_else(|| format!("{} has no build tools", tools.display()))?;
    let name = if cfg!(windows) {
        "apksigner.bat"
    } else {
        "apksigner"
    };
    Ok(newest.join(name))
}

/// `36.1.0` as `[36, 1, 0]`, so that 36 comes after 9.
fn version_numbers(path: &Path) -> Vec<u32> {
    path.file_name()
        .unwrap_or_default()
        .to_string_lossy()
        .split(['.', '-'])
        .map(|part| part.parse().unwrap_or(0))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_version_leaves_out_the_version_code() {
        assert_eq!(
            version_in("name: sh4downome\n# A comment\nversion: 5.0.0+1\n").as_deref(),
            Some("5.0.0")
        );
        assert_eq!(version_in("version: 5.1.2\n").as_deref(), Some("5.1.2"));
        assert_eq!(version_in("name: sh4downome\n"), None);
    }

    #[test]
    fn build_tools_are_compared_by_number() {
        let mut found = [
            Path::new("9.0.0"),
            Path::new("36.1.0"),
            Path::new("36.0.0-rc1"),
        ];
        found.sort_by_key(|path| version_numbers(path));
        assert_eq!(found.last(), Some(&Path::new("36.1.0")));
    }
}
