//! Plays clicks through the speakers, to judge them by ear. Run `cargo listen` for instructions.

use std::error::Error;
use std::io;
use std::process::ExitCode;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError};
use std::thread;
use std::time::Duration;

use sh4downome_audio::{Command, Player, PlayerEvent, SoundSet, Volume};
use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Polyrhythm, PolyrhythmSpan, Practice, Rhythm, Tempo, TimeSignature,
    built_in_subdivisions,
};

const HELP: &str = "\
Plays a bar of 4/4 over and over, with the first beat accented.

  cargo listen all                       every sound set in turn
  cargo listen hihat                     one sound set
  cargo listen \"wooden 2\" 140 eighths    with a tempo and rhythm

Tempo:   1 to 300. Without one, 120.
Rhythm:  quarters, eighths, triplets, sixteenths, or a polyrhythm such as 3:2.
         Without one, quarters.
Sounds:  ";

/// What to type for some of the built-in subdivisions, and their names.
const RHYTHMS: [(&str, &str); 4] = [
    ("quarters", "Quarter Note"),
    ("eighths", "Eighth Notes"),
    ("triplets", "Eighth Triplets"),
    ("sixteenths", "Sixteenth Notes"),
];

const REFRESH_EVERY: Duration = Duration::from_millis(20);

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let played = match args[..] {
        [sound] => listen(sound, "120", "quarters"),
        [sound, tempo] => listen(sound, tempo, "quarters"),
        [sound, tempo, rhythm] => listen(sound, tempo, rhythm),
        _ => {
            println!("{HELP}{}", SoundSet::ALL.map(SoundSet::name).join(", "));
            return ExitCode::SUCCESS;
        }
    };
    if let Err(problem) = played {
        eprintln!("{problem}. Run `cargo listen` for instructions.");
        return ExitCode::FAILURE;
    }
    ExitCode::SUCCESS
}

fn listen(sound: &str, tempo: &str, rhythm: &str) -> Result<(), Box<dyn Error>> {
    let sets = sound_sets(sound)?;
    let bpm = tempo
        .parse()
        .map_err(|_| format!("\"{tempo}\" is not a tempo"))?;
    let bar = BarPlan::new(
        TimeSignature::new(4, 4)?,
        &find_rhythm(rhythm)?,
        Accents::NONE.with(0, true),
    )?;
    let mut player = Player::open(sets[0], Volume::FULL, bar, Tempo::new(bpm)?)?;
    let enter = enter_presses();
    println!("{bpm} BPM, {rhythm}");
    for (index, &set) in sets.iter().enumerate() {
        player.send(Command::ChangeSound(set));
        player.send(Command::Start(Practice::default()));
        let is_last = index + 1 == sets.len();
        let next = if is_last { "finish" } else { "hear the next" };
        println!("{:<10} press Enter to {next}", set.name());
        while enter.recv_timeout(REFRESH_EVERY) == Err(RecvTimeoutError::Timeout) {
            print_news(&mut player);
        }
    }
    Ok(())
}

fn print_news(player: &mut Player) {
    while let Some(event) = player.next_event() {
        match event {
            PlayerEvent::PlayingOn { device } => println!("  (playing on {device})"),
            PlayerEvent::NoSound(problem) => println!("  (no sound: {problem})"),
            PlayerEvent::StoppedBySleep => println!("  (stopped, the computer was asleep)"),
            PlayerEvent::Heard(_) => {}
        }
    }
}

/// Waits for Enter on another thread, so that news can be shown in the meantime.
fn enter_presses() -> Receiver<()> {
    let (pressed, presses) = mpsc::channel();
    thread::spawn(move || {
        while io::stdin().read_line(&mut String::new()).is_ok() && pressed.send(()).is_ok() {}
    });
    presses
}

fn sound_sets(name: &str) -> Result<Vec<SoundSet>, String> {
    if name.eq_ignore_ascii_case("all") {
        return Ok(SoundSet::ALL.to_vec());
    }
    let plain = |name: &str| name.replace([' ', '_', '-'], "").to_lowercase();
    SoundSet::ALL
        .into_iter()
        .find(|set| plain(set.name()) == plain(name))
        .map(|set| vec![set])
        .ok_or_else(|| format!("There is no sound set called \"{name}\""))
}

fn find_rhythm(name: &str) -> Result<Rhythm, Box<dyn Error>> {
    if let Some((main, secondary)) = name.split_once(':') {
        let ratio = Polyrhythm::new(main.parse()?, secondary.parse()?, PolyrhythmSpan::Bar)?;
        return Ok(Rhythm::Polyrhythm(ratio));
    }
    let (_, full_name) = RHYTHMS
        .into_iter()
        .find(|(short, _)| short.eq_ignore_ascii_case(name))
        .ok_or_else(|| format!("There is no rhythm called \"{name}\""))?;
    built_in_subdivisions(BeatUnit::Quarter)?
        .into_iter()
        .find(|built_in| built_in.name == full_name)
        .map(|built_in| Rhythm::Subdivision(built_in.pattern))
        .ok_or_else(|| format!("\"{full_name}\" is missing").into())
}
