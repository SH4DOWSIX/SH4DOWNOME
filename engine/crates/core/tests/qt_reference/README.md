# Qt reference bars

`bars.tsv` lists the bars the Qt app 4.0.1 plays. `../qt_comparison.rs` compares the new engine with it.

`main.cpp` wrote the list by calling the Qt app's own `buildBarSchedule`, from `src/audioengine.cpp`. It covers every built-in subdivision, with and without a silenced first note, every note value, and a range of polyrhythms, each in simple and compound time at two tempos and sample rates.

In the last column, `^` marks an accent and `-` a rest. Numbers are samples from the start of the bar.

The list only needs rebuilding if more cases are added. That needs Qt and the MinGW tools on the `PATH`, as in the main README:

```
cmake -S . -B build -G Ninja -DCMAKE_PREFIX_PATH=D:/Qt/6.11.1/mingw_64
cmake --build build
build/qt_reference bars.tsv
```
