/// The Italian names, with their slowest and fastest BPM. Some share a limit.
const _markings = [
  ('Grave', 1, 40),
  ('Largo', 40, 60),
  ('Larghetto', 60, 66),
  ('Adagio', 66, 76),
  ('Andante', 76, 108),
  ('Moderato', 108, 120),
  ('Allegro', 120, 168),
  ('Vivace', 168, 176),
  ('Presto', 176, 200),
  ('Prestissimo', 200, 208),
  ('Speeeeed!', 209, 300),
];

/// The name of a tempo, or both names where one ends and the next begins.
String tempoMarking(int bpm) => [
  for (final (name, slowest, fastest) in _markings)
    if (bpm >= slowest && bpm <= fastest) name,
].join(' / ');
