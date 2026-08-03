# Music

Drop the finished `.wav` tracks straight into this folder using exactly these
names. Nothing in the code needs to change when you do — `LevelData.music_path`
already points at them, and `audio_manager.gd` plays silence for any file that is
not here yet.

| File           | Used by            | Suggested job                                  |
|----------------|--------------------|------------------------------------------------|
| `menu.wav`     | Main menu          | Slow, spacious, loops forever without annoying  |
| `level_01.wav` | 1. FIRST CONTACT   | Light, curious. Teaches thrust                  |
| `level_02.wav` | 2. PASTURE         | Playful. The cows arrive                        |
| `level_03.wav` | 3. NEEDLE          | Tense, tight, percussive. Precision flying      |
| `level_04.wav` | 4. DRIFT           | Floating, uneasy. First enemy                   |
| `level_05.wav` | 5. ASCENT          | Rising, building. Vertical climb                |
| `level_06.wav` | 6. PURSUIT         | Driving, urgent. Being chased                   |
| `level_07.wav` | 7. OPEN THROTTLE   | The showpiece. Fastest track on the record      |
| `level_08.wav` | 8. AREA 51         | Everything at once. Finale                      |

## Import settings

After you copy a file in, select it in the Godot FileSystem dock, open the
**Import** tab and:

1. Tick **Loop**.
2. Set **Loop Begin** to the sample where the intro ends, so the loop point is
   musical rather than a hard restart at zero.
3. Click **Reimport**.

## A note on size

Godot loads WAV entirely into memory: roughly 30 MB for a three minute stereo
44.1 kHz track, so nine of them is about 270 MB. That is fine for a desktop
download and far too much for web. If the download gets uncomfortable, re-encode
the same tracks to OGG and change the `music_path` in each
`resources/level_data/*.tres`. No code changes.

No file in this folder is generated. All music is composed and produced by hand.
