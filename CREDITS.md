# Credits and licences

## Engine
Made with Godot Engine 4.7.2 (https://godotengine.org), (c) Juan Linietsky, Ariel Manzur and the Godot Engine contributors, MIT licence. Godot is credited as a courtesy; the engine's own licence texts are bundled inside the exported game by Godot.

## Art and icons
All visual art in the game is original work for this project. The inked 3D look is drawn by code (`view3d/`), with pen textures made by `tools/make-ink-textures.py` and menu pictures made by `tools/draw-menu-backdrop.gd`; the plaques of the menus come from `tools/make-menu-textures.py`. The app icon, launcher icons, TV banner and splash are original placeholder work (flat shapes: a shepherd's crook and a star; `icon.svg`, `icons/`, `tools/make-icons.py`). The concept pictures in `docs/concept/` are original project work and are not part of the game. They are not derived from the Godot logo.

## Music
All 21 tracks in `audio/music/` are original work for this project, composed as notes in `tools/make-music.py` and played by FluidSynth (used as a tool only, not part of the game) with the FluidR3 GM soundfont by Frank Wen (MIT licence).

## Sound effects
| File or folder | Pack | Author | Licence | Source |
|---|---|---|---|---|
| audio/effects/impact*.ogg, footstep*.ogg | Impact Sounds 1.0 (130 files; file names renamed from underscores to hyphens; licence text kept in audio/effects/license-kenney-impact-sounds.txt) | Kenney (kenney.nl) | CC0 1.0 | https://kenney.nl/assets/impact-sounds |
| audio/effects/sheep-baa.ogg | Sheep Baa (OGG, from the Freesound recording "Sheep bleat.wav" by mikewest) | AntumDeluge (OpenGameArt); original recording mikewest | CC0 1.0 (both) | https://opengameart.org/node/132779 and https://freesound.org/s/414342/ |
| audio/effects/menu-move.wav, menu-ok.wav | Menu sounds, made by `tools/make-menu-sounds.py` | This project | own work | — |
| audio/effects/horn.ogg | War horn, made by `tools/make-horn.py` | This project | own work | — |

In use: `sheep-baa.ogg` and the Kenney files listed in `data/audio.json` (stone throw and hit, hurt, harp and win bells and similar). The other Kenney files stay in the repository but are excluded from the exported game by `exclude_filter` in `export_presets.cfg`; they are CC0 like the rest. The Kenney licence text is kept next to the files in `audio/effects/license-kenney-impact-sounds.txt`.

## Narration
The recordings in `audio/narration/` are AI voices, not real people, made with `tools/make-voices.py` from the game's own lines. The models are tools only and are not part of the game.

| Speaker | Model | Author | Licence | Source |
|---|---|---|---|---|
| David | Qwen3-TTS 1.7B (voices invented from a description, kept in `tools/voices/`) | Qwen team, Alibaba Cloud | Apache 2.0 | https://huggingface.co/Qwen/Qwen3-TTS-12Hz-1.7B-Base |
| Everyone else | Kokoro-82M v1.0 | hexgrad | Apache 2.0 | https://huggingface.co/hexgrad/Kokoro-82M |

## Fonts
| File | Font | Author | Licence | Source |
|---|---|---|---|---|
| theme/fonts/cinzel.ttf | Cinzel (titles and headings) | The Cinzel Project Authors | SIL OFL 1.1 (theme/fonts/license-cinzel.txt) | https://github.com/google/fonts/tree/main/ofl/cinzel |
| theme/fonts/alegreya.ttf | Alegreya (all other text) | The Alegreya Project Authors | SIL OFL 1.1 (theme/fonts/license-alegreya.txt) | https://github.com/google/fonts/tree/main/ofl/alegreya |

Credit is given as a courtesy for every CC0 item; none of them requires attribution.
