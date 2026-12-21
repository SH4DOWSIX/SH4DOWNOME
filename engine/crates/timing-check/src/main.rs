//! Measures the timing of what is really played. Run `cargo timing-check` for instructions.

use std::error::Error;
use std::fs;
use std::process::ExitCode;

use sh4downome_audio::{ClickSounds, Command, Player, PlayerEvent, SoundSet, Volume, decode_wav};
use sh4downome_core::{Accents, BarPlan, Practice, SampleRate, Tempo};
use timing_check::computer::{BusyComputer, this_version};
use timing_check::expected::shortest_gap;
use timing_check::finder::{Finder, RECOGNISED_BY_MS};
use timing_check::known_errors::{self, KNOWN_ERRORS};
use timing_check::measure::Measurement;
use timing_check::parse::{self, RHYTHM_HELP};
use timing_check::recorder::Recorder;
use timing_check::report::{self, Circumstances};

const HELP: &str = "\
Measures the timing of clicks, sample by sample.

  cargo timing-check prove                         measure recordings with known errors
  cargo timing-check play hihat 130 eighths        play, record and measure
  cargo timing-check record \"Qt app\" hihat 130 eighths
                                                   measure another app. Start it afterwards
  cargo timing-check file click.wav hihat 130 eighths
                                                   measure a mono, 16-bit sound file

Nothing else may make a sound while recording, because everything is recorded.

Options:
  --meter 6/8         without it, 4/4
  --accents 1,3       beats, or none. Without it, the first beat
  --minutes 60        without it, 1
  --volume 90         without it, 50. Only for play
  --busy              keep every processor core busy
  --save NAME         save the report as docs/timing-reports/NAME.md

";

const DEFAULT_VOLUME: u8 = 50;

type Outcome<T> = Result<T, Box<dyn Error>>;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(args) {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(problem) => {
            eprintln!("{problem}. Run `cargo timing-check` for instructions.");
            ExitCode::FAILURE
        }
    }
}

/// Gives whether the measurement passed.
fn run(args: Vec<String>) -> Outcome<bool> {
    let (words, options) = Options::read(args)?;
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    match words[..] {
        ["prove"] => prove(&options),
        ["play", sound, tempo, rhythm] => play(&Music::new(sound, tempo, rhythm, &options)?),
        ["record", app, sound, tempo, rhythm] => {
            let music = Music::new(sound, tempo, rhythm, &options)?;
            println!("Recording. Start {app} now.");
            record(&music, app.to_owned(), None)
        }
        ["file", path, sound, tempo, rhythm] => {
            measure_file(path, &Music::new(sound, tempo, rhythm, &options)?)
        }
        [] => {
            println!("{HELP}{RHYTHM_HELP}");
            println!("Sounds:  {}", SoundSet::ALL.map(SoundSet::name).join(", "));
            Ok(true)
        }
        _ => Err("That is not a command".into()),
    }
}

struct Options {
    meter: String,
    accents: Accents,
    minutes: f64,
    volume: u8,
    busy: bool,
    save: Option<String>,
}

impl Options {
    /// Splits the options from everything else.
    fn read(args: Vec<String>) -> Outcome<(Vec<String>, Self)> {
        let mut words = Vec::new();
        let mut options = Self {
            meter: "4/4".to_owned(),
            accents: Accents::NONE.with(0, true),
            minutes: 1.0,
            volume: DEFAULT_VOLUME,
            busy: false,
            save: None,
        };
        let mut args = args.into_iter();
        while let Some(arg) = args.next() {
            let mut value = || args.next().ok_or(format!("{arg} needs a value"));
            match arg.as_str() {
                "--meter" => options.meter = value()?,
                "--accents" => options.accents = parse::accents(&value()?)?,
                "--minutes" => options.minutes = value()?.parse()?,
                "--volume" => options.volume = value()?.parse()?,
                "--save" => options.save = Some(value()?),
                "--busy" => options.busy = true,
                option if option.starts_with("--") => {
                    return Err(format!("There is no option {option}").into());
                }
                _ => words.push(arg),
            }
        }
        Ok((words, options))
    }
}

/// What should be heard, and how to measure it.
struct Music<'a> {
    set: SoundSet,
    tempo: Tempo,
    bar: BarPlan,
    description: String,
    options: &'a Options,
}

impl<'a> Music<'a> {
    fn new(sound: &str, tempo: &str, rhythm: &str, options: &'a Options) -> Outcome<Self> {
        let set = parse::sound_set(sound)?;
        let tempo = parse::tempo(tempo)?;
        let signature = parse::time_signature(&options.meter)?;
        let plan = parse::rhythm(rhythm, signature.beat_unit())?;
        let bar = BarPlan::new(signature, &plan, options.accents)?;
        let gap = shortest_gap(&bar, tempo).ok_or("A rhythm without clicks cannot be measured")?;
        if gap * 1_000.0 < f64::from(RECOGNISED_BY_MS) {
            return Err(
                format!("Clicks closer than {RECOGNISED_BY_MS} ms cannot be measured").into(),
            );
        }
        let (name, bpm, meter) = (set.name(), tempo.bpm(), &options.meter);
        Ok(Self {
            set,
            tempo,
            bar,
            description: format!("{name}, {bpm} BPM, {rhythm} in {meter}"),
            options,
        })
    }

    /// Prints and saves the report. Gives whether it is a pass.
    fn report(&self, run: &Circumstances, found: &Measurement) -> Outcome<bool> {
        let report = report::write(run, found);
        println!("\n{report}");
        if let Some(name) = &self.options.save {
            let title = format!("Timing: {}", self.description);
            println!("Saved {}", report::save(name, &title, &report)?.display());
        }
        Ok(report::problems(run, found).is_empty())
    }
}

fn prove(options: &Options) -> Outcome<bool> {
    let sounds = known_errors::load_sounds()?;
    let mut all_measured = true;
    let mut table = "| Deliberate error | Worst gap | Drift | Reported problems | Measured correctly, all sound sets |\n\
        |---|---|---|---|---|\n"
        .to_owned();
    for error in &KNOWN_ERRORS {
        let (found, _) = error.check(&sounds, SoundSet::Default)?;
        let mut is_measured = true;
        for set in SoundSet::ALL {
            is_measured &= error.check(&sounds, set)?.1;
        }
        all_measured &= is_measured;
        let problems = found.problems();
        table += &format!(
            "| {} | {} | {} | {} | {} |\n",
            error.name,
            report::offset(&found, found.worst_gap.ms),
            report::offset(&found, found.drift_ms),
            if problems.is_empty() {
                "none, a pass".to_owned()
            } else {
                problems.join("; ")
            },
            if is_measured { "yes" } else { "**NO**" },
        );
    }
    let report = format!(
        "{}, {}. Sound files of {}. Figures are for the Default sound set.\n\n{table}",
        report::today(),
        this_version(),
        known_errors::SETTINGS
    );
    println!("{report}");
    if let Some(name) = &options.save {
        let path = report::save(name, "Proof that timing-check finds errors", &report)?;
        println!("Saved {}", path.display());
    }
    Ok(all_measured)
}

fn play(music: &Music) -> Outcome<bool> {
    let volume = Volume::from_percent(music.options.volume);
    let mut player = Player::open(music.set, volume, music.bar.clone(), music.tempo)?;
    player.send(Command::Start(Practice::default()));
    let app = format!("{}, volume {}%", this_version(), music.options.volume);
    record(music, app, Some(player))
}

/// Records and measures, whoever plays.
fn record(music: &Music, app: String, mut player: Option<Player>) -> Outcome<bool> {
    let is_other_app = player.is_none();
    let mut recorder = Recorder::start()?;
    let hz = recorder.sample_rate.hz();
    let sounds = ClickSounds::load(recorder.sample_rate)?;
    let mut finder = Finder::new(&sounds, music.set);
    let _busy = music.options.busy.then(BusyComputer::start);

    let wanted = (music.options.minutes * 60.0 * f64::from(hz)) as u64;
    let mut ended_early = None;
    while finder
        .first_click()
        .is_none_or(|first| finder.end() - first < wanted)
    {
        match recorder.next_part() {
            Ok(sound) => finder.listen(&sound),
            // Another app may not have been started yet.
            Err(_) if player.is_none() && finder.end() == 0 => {}
            Err(problem) => {
                ended_early = Some(problem.to_string());
                break;
            }
        }
        while let Some(event) = player.as_mut().and_then(Player::next_event) {
            print_news(&event);
        }
    }
    drop(player);

    let found = Measurement::new(
        &finder.finish(),
        recorder.interruptions(),
        &music.bar,
        music.tempo,
        hz,
    );
    let load = if music.options.busy {
        "every processor core kept busy"
    } else {
        "normal use"
    };
    let found = if is_other_app {
        found
            .with_unknown_shape()
            .ok_or("The clicks differ too much from the sound files to be measured")?
    } else {
        found
    };
    let run = Circumstances {
        app,
        device: format!("{}, {hz} Hz, recorded digitally", recorder.device),
        settings: music.description.clone(),
        load: load.to_owned(),
        sound_card_ppm: recorder.sound_card_ppm(),
        ended_early,
    };
    music.report(&run, &found)
}

fn print_news(event: &PlayerEvent) {
    match event {
        PlayerEvent::PlayingOn { device } => println!("Playing on {device}"),
        PlayerEvent::NoSound(problem) => println!("No sound: {problem}"),
        PlayerEvent::StoppedBySleep => println!("Stopped, the computer was asleep"),
        PlayerEvent::Heard(_) => {}
    }
}

fn measure_file(path: &str, music: &Music) -> Outcome<bool> {
    let recording = decode_wav(&fs::read(path)?).ok_or("That is not a mono, 16-bit sound file")?;
    let sounds = ClickSounds::load(SampleRate::new(recording.hz)?)?;
    let mut finder = Finder::new(&sounds, music.set);
    finder.listen(&recording.samples);
    let found = Measurement::new(&finder.finish(), &[], &music.bar, music.tempo, recording.hz);
    let run = Circumstances {
        app: format!("the sound file {path}"),
        settings: music.description.clone(),
        ..Circumstances::default()
    };
    music.report(&run, &found)
}
