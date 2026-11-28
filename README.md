# The Witch of Arcadia

*Where the Bitter Fades* — 《阿卡迪亚的魔女：忘却苦涩的幻想剧》

A narrative pixel-art game made for **GitHub Game Off 2026** (theme: **SHIFT**).

Set on a university campus, the game lets you shift at any moment between **Reality** and **Arcadia**,
a dreamlike world that overlays it: the background and everyone's clothes change while you stand still.
Investigate both worlds, gather evidence, and face the Witch of Arcadia in a courtroom showdown.
About 45 minutes, linear, fully playable in English and Chinese (中文).

**Play it on itch.io:** https://welyricst.itch.io/the-witch-of-arcadia (Windows)

## Controls

| Key | Action |
| --- | --- |
| A / D or ← / → | Walk |
| Double-tap A / D, or hold Ctrl | Run |
| Space | Jump |
| E | Interact / talk / go to |
| Left click / E | Next line |
| Hold Shift | Shift between Reality and Arcadia (once unlocked) |
| Tab | Evidence and people (present evidence in court) |
| Esc | Pause: save, load, settings |

## Running from source

1. Install [Godot 4.7.2](https://godotengine.org/) (standard build, not .NET).
2. Open `project.godot` and press F5. The first import takes a minute.

To build a Windows release, install the 4.7.2 export templates and use the
"Windows Desktop" preset (`Project > Export`).

## Credits

- Design, writing, programming, English localization: WeLyricsT
- Character and environment art: E.C. Idle, Working Rat
- Sound design and recording: WeLyricsT, E.C. Idle
- Court music *White Glove Gambit*: composed by the team
- Created with assistance from Claude Code and Codex

## Third-party assets

These keep their own licenses and are **not** covered by the MIT License:

- **Music** (`audio/bgm/`, except `bgm_court_*`) — 轶事性知识, Lantern, 洛卡德物质交换, Disease, 命题性知识, 南方尘埃, 缧绁 by 乌鸦Producer;
  小镇 by 黑曜.
- **Sound effects** (`audio/sfx/`) — Kenney (CC0); Sonniss GDC Game Audio Bundle; Pixabay; Freesound (CC0):
  xyzr_kx, Breviceps, geoneo0, IanStarGem; footsteps by congusbongus (CC-BY 3.0).
- **Instrument samples** used in the court music — VSCO 2 Community Edition (CC0),
  Sonatina Symphonic Orchestra (Creative Commons Sampling Plus 1.0).
- **Font** — [Fusion Pixel](https://github.com/TakWolf/fusion-pixel-font) by TakWolf (SIL OFL 1.1),
  included in [`fonts/`](fonts/) with its license files.

## License

Source code, original art and the court music: [MIT](LICENSE) © 2026 Witches Never Sleep.
Third-party assets listed above keep their own licenses.
