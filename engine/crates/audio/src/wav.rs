/// A recording as it was stored.
#[derive(Clone, Debug, PartialEq)]
pub struct Recording {
    /// From -1 to 1.
    pub samples: Vec<f32>,
    /// Samples per second.
    pub hz: u32,
}

const PCM: u16 = 1;
const MONO: u16 = 1;
const BITS_PER_SAMPLE: u16 = 16;
const FULL_SCALE: f32 = 32_768.0;

/// Reads a mono, 16-bit WAV file, which is what every click sound is. Anything else gives `None`.
pub fn decode(file: &[u8]) -> Option<Recording> {
    let mut rest = file.strip_prefix(b"RIFF")?.get(4..)?;
    rest = rest.strip_prefix(b"WAVE")?;

    let mut hz = None;
    loop {
        let (name, after_name) = rest.split_first_chunk::<4>()?;
        let (length, after_length) = after_name.split_first_chunk::<4>()?;
        let length = usize::try_from(u32::from_le_bytes(*length)).ok()?;
        let content = after_length.get(..length)?;
        match name {
            b"fmt " => hz = Some(read_sample_rate(content)?),
            b"data" => {
                return Some(Recording {
                    samples: read_samples(content),
                    hz: hz?,
                });
            }
            _ => {}
        }
        // Chunks start on even bytes.
        rest = after_length.get(length.checked_next_multiple_of(2)?..)?;
    }
}

/// Reads the `fmt ` chunk, and checks that it describes a format this file can read.
fn read_sample_rate(format: &[u8]) -> Option<u32> {
    let number_at = |at: usize| {
        let bytes = format.get(at..)?.first_chunk::<2>()?;
        Some(u16::from_le_bytes(*bytes))
    };
    let supported =
        number_at(0)? == PCM && number_at(2)? == MONO && number_at(14)? == BITS_PER_SAMPLE;
    let hz = u32::from_le_bytes(*format.get(4..)?.first_chunk::<4>()?);
    (supported && hz > 0).then_some(hz)
}

fn read_samples(data: &[u8]) -> Vec<f32> {
    let (samples, _) = data.as_chunks::<2>();
    samples
        .iter()
        .map(|&bytes| f32::from(i16::from_le_bytes(bytes)) / FULL_SCALE)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn chunk(name: &[u8; 4], content: &[u8]) -> Vec<u8> {
        let mut chunk = name.to_vec();
        chunk.extend((content.len() as u32).to_le_bytes());
        chunk.extend(content);
        chunk.resize(chunk.len().next_multiple_of(2), 0);
        chunk
    }

    fn format(channels: u16, bits: u16) -> Vec<u8> {
        let mut format = Vec::new();
        format.extend(PCM.to_le_bytes());
        format.extend(channels.to_le_bytes());
        format.extend(44_100_u32.to_le_bytes());
        format.extend([0; 6]);
        format.extend(bits.to_le_bytes());
        chunk(b"fmt ", &format)
    }

    fn wav(chunks: &[Vec<u8>]) -> Vec<u8> {
        let mut content = b"WAVE".to_vec();
        content.extend(chunks.concat());
        chunk(b"RIFF", &content)
    }

    fn data() -> Vec<u8> {
        let samples = [0_i16, 16_384, i16::MIN].map(i16::to_le_bytes);
        chunk(b"data", &samples.concat())
    }

    #[test]
    fn samples_and_rate_are_read() {
        let recording = decode(&wav(&[format(1, 16), data()])).unwrap();
        assert_eq!(recording.hz, 44_100);
        assert_eq!(recording.samples, [0.0, 0.5, -1.0]);
    }

    #[test]
    fn other_chunks_are_skipped() {
        let extra = chunk(b"id3 ", b"odd");
        let file = wav(&[extra.clone(), format(1, 16), extra, data()]);
        assert_eq!(decode(&file).unwrap().samples.len(), 3);
    }

    #[test]
    fn formats_no_click_sound_uses_are_refused() {
        assert_eq!(decode(&wav(&[format(2, 16), data()])), None);
        assert_eq!(decode(&wav(&[format(1, 24), data()])), None);
        assert_eq!(decode(&wav(&[data()])), None);
    }

    #[test]
    fn a_file_cut_short_is_refused() {
        let file = wav(&[format(1, 16), data()]);
        for length in 0..file.len() {
            assert_eq!(decode(&file[..length]), None, "{length} bytes");
        }
    }
}
