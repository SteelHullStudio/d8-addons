# xmas_music

A small music generator for the d8-radio resource. It computes four gentle Christmas carols and eight short
station jingles, encodes them as Ogg Vorbis (stereo, 44.1 kHz) into `resources/d8-radio/audio/`, writes
`resources/d8-radio/shared/music.lua` with the exact durations, and checks every file (`CHECK.md`).

The melodies are traditional public-domain tunes (Good King Wenceslas, O Come All Ye Faithful, The First Noel,
Angels We Have Heard on High), written out by hand in `xmas_music.py` as note numbers and beats. No recordings,
samples or note files are used: every sound is calculated.

- bells: additive inharmonic partials (hum, prime, tierce, quint, nominal) with a short strike
- sleigh bells: clusters of high inharmonic partials with noise bursts
- music box: bright plucked partials with a fast decay
- strings: detuned band-limited saws with a slow attack through a gentle low-pass
- bass: a soft rounded tone
- room: a few early reflections and a light Schroeder reverb

## Run

Needs Python 3 with numpy, and ffmpeg with libvorbis (set `FFMPEG` if it is not on the PATH).

```sh
python3 -m venv venv && venv/bin/pip install numpy
venv/bin/python xmas_music.py                    # everything: audio, music.lua, CHECK.md
venv/bin/python xmas_music.py --only snow        # just the pieces whose id contains 'snow'
venv/bin/python xmas_music.py --only first-noel --preview 10   # first 10 seconds, for a quick test
venv/bin/python xmas_music.py --copy /some/folder # also copy the .ogg files there
```

The program exits with 1 when a check fails: peak must stay below -1 dBFS, carols at -16 LUFS within 1.5 dB of
each other, no click at the start or end, the carols end in silence so they loop cleanly, every file under 2 MB.

License: MIT, see `LICENSE` in the repository root.
