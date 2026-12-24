# Check of the rendered music

Measured on the decoded .ogg files by `xmas_music.py`.

Rules: peak below -1 dBFS; carols at -16 LUFS and within 1.5 dB of each other, jingles at -15 LUFS (BS.1770 K-weighting with gates); first and last sample near 0 and a quiet first 10 ms (no click); the carols end in silence (last 10 ms below -60 dB) so they loop cleanly; carols 60-120 s, jingles 2-5 s; every file under 2 MB.

| file | seconds | KB | peak dBFS | LUFS | RMS dBFS | first / last sample | first / last 10 ms RMS dB | check |
|---|---|---|---|---|---|---|---|---|
| carol-good-king-wenceslas.ogg | 92.340 | 718 | -4.51 | -16.05 | -18.48 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| carol-o-come-all-ye-faithful.ogg | 110.415 | 856 | -3.37 | -16.04 | -18.41 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| carol-first-noel.ogg | 98.540 | 771 | -4.82 | -16.06 | -18.69 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| carol-angels-we-have-heard.ogg | 106.740 | 834 | -2.90 | -16.05 | -18.64 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| jingle-welcome.ogg | 3.600 | 42 | -3.37 | -15.00 | -18.67 | 0.0e+00 / 4.8e-07 | -240.0 / -121.4 | pass |
| jingle-present.ogg | 2.800 | 34 | -6.37 | -15.00 | -20.44 | 0.0e+00 / 6.8e-07 | -240.0 / -114.9 | pass |
| jingle-sleigh.ogg | 4.200 | 50 | -4.28 | -15.02 | -19.12 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| jingle-hour.ogg | 4.800 | 42 | -4.69 | -14.99 | -18.14 | 0.0e+00 / 4.6e-08 | -240.0 / -120.4 | pass |
| jingle-snow.ogg | 4.300 | 46 | -4.82 | -15.00 | -19.30 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| jingle-cheer.ogg | 2.900 | 34 | -3.33 | -15.03 | -19.43 | 0.0e+00 / 7.0e-07 | -240.0 / -114.7 | pass |
| jingle-goodnight.ogg | 4.800 | 51 | -3.54 | -15.02 | -18.75 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |
| jingle-newyear.ogg | 4.400 | 50 | -3.02 | -15.00 | -19.10 | 0.0e+00 / 0.0e+00 | -240.0 / -240.0 | pass |

Carols: mean -16.05 LUFS. 12 of 12 pass.
