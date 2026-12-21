// Writes the bars the Qt app would play, one per line, for ../qt_comparison.rs to check against.
#include <QFile>
#include <QStringList>

#include "audioengine.h"
#include "pickers.inc"

struct Signature { int top; int bottom; bool compound; };

static const QVector<Signature> kSignatures = {
    {1, 4, false}, {2, 4, false}, {3, 4, false}, {4, 4, false}, {5, 4, false}, {4, 2, false},
    {3, 8, false}, {7, 8, false}, {5, 16, false}, {6, 8, true}, {9, 8, true}, {12, 8, true},
};
struct Playback { int bpm; int sampleRate; };
static const QVector<Playback> kPlaybacks = {{120, 48000}, {130, 44100}};

static QString notesToText(const QVector<SubdivisionPulse>& pulses) {
    QStringList notes;
    for (const auto& pulse : pulses)
        notes << (pulse.isRest ? "-" : pulse.accent ? "^" : "") + noteValueToString(pulse.noteValue);
    return notes.join(' ');
}

static void writeBar(QFile& out, const QString& kind, const QString& name, const QString& detail,
                     EngineParams params, const Signature& signature) {
    params.numerator = signature.top;
    params.denominator = signature.bottom;
    const int beats = signature.compound ? signature.top / 3 : signature.top;
    QString accents;
    for (int beat = 0; beat < beats; ++beat) {
        params.accents.push_back(beat % 2 == 0);
        accents += beat % 2 == 0 ? '1' : '0';
    }
    for (const auto& playback : kPlaybacks) {
        params.bpm = playback.bpm;
        const BarSchedule bar = buildBarSchedule(params, false, playback.sampleRate);
        QStringList pulses;
        for (const auto& pulse : bar.pulses)
            pulses << (pulse.isRest ? "-" : pulse.accent ? "^" : "") + QString::number(pulse.samplePosInBar);
        const QStringList columns = {
            kind, name, detail, QString("%1/%2").arg(signature.top).arg(signature.bottom), accents,
            QString::number(playback.bpm), QString::number(playback.sampleRate),
            QString::number(bar.barLengthSamples), pulses.join(' ')};
        out.write((columns.join('\t') + '\n').toUtf8());
    }
}

static void writePattern(QFile& out, const SubdivisionPattern& pattern, const Signature& signature) {
    EngineParams params;
    params.subdivision = pattern;
    const bool custom = pattern.category == SubdivisionCategory::Custom;
    writeBar(out, custom ? "custom" : "subdivision", pattern.name, notesToText(pattern.pulses), params, signature);
}

static void writeSubdivisions(QFile& out) {
    for (const auto& signature : kSignatures) {
        const auto patterns = pickerStandard(signature.compound) + pickerComposite(signature.compound)
                            + pickerTuplets(signature.compound);
        for (SubdivisionPattern pattern : patterns) {
            writePattern(out, pattern, signature);
            pattern.pulses.first().isRest = true;
            writePattern(out, pattern, signature);
        }
    }
}

static void writePolyrhythms(QFile& out) {
    // The ratios offered as presets, plus the largest and an uneven one.
    const QVector<QPair<int, int>> ratios = {{3, 2}, {4, 3}, {5, 4}, {5, 3}, {7, 4}, {16, 15}, {13, 11}};
    for (const auto& signature : kSignatures) {
        const int beats = signature.compound ? signature.top / 3 : signature.top;
        for (const auto& ratio : ratios) {
            for (const bool perBeat : {true, false}) {
                EngineParams params;
                params.polyrhythmEnabled = true;
                // The same multiplication as enginePolyrhythmForSection in MetronomeController.cpp.
                params.polyMain = ratio.first * (perBeat ? beats : 1);
                params.polySecondary = ratio.second * (perBeat ? beats : 1);
                writeBar(out, "polyrhythm", perBeat ? "beat" : "bar",
                         QString("%1:%2").arg(ratio.first).arg(ratio.second), params, signature);
            }
        }
    }
}

static void writeCustomPatterns(QFile& out) {
    const auto lastNote = static_cast<int>(NoteValue::NonupletSixteenth);
    for (const Signature& signature : {Signature{4, 4, false}, Signature{3, 8, false}, Signature{6, 8, true}}) {
        QVector<SubdivisionPulse> everyNote;
        for (int value = 0; value <= lastNote; ++value) {
            // Every note value on its own, between plain notes so that its length shows.
            const auto note = static_cast<NoteValue>(value);
            writePattern(out, {SubdivisionCategory::Custom, "One note",
                {{NoteValue::Eighth, false, true}, {note, value % 3 == 1, false}, {NoteValue::Eighth, false, false}}}, signature);
            if (note != NoteValue::TripletThirtySecond)
                everyNote.push_back({note, value % 5 == 0, value % 4 == 1});
        }
        writePattern(out, {SubdivisionCategory::Custom, "Every note", everyNote}, signature);
    }
}

int main(int argc, char** argv) {
    if (argc != 2) return 1;
    QFile out(QString::fromLocal8Bit(argv[1]));
    if (!out.open(QIODevice::WriteOnly)) return 1;
    out.write("# kind\tname\tnotes or ratio\ttime signature\taccents\tBPM\tsample rate\tbar length\tclicks\n");
    writeSubdivisions(out);
    writePolyrhythms(out);
    writeCustomPatterns(out);
    return 0;
}
