# Ninja Runner: Shadow Echo

A 2D story game made in Godot 4.7 (GL Compatibility). Run, talk, fight bosses, in one seamless scene.

## Play
Open the folder in Godot 4.7 and press F5.

| Key | Action |
|---|---|
| Space / W / Up | jump (press twice for a double jump) |
| A D / arrows | move (in fights) |
| J / X / click | throw kunai |
| K / Shift | dash (unlocked in chapter 2) |
| L / C | parry (unlocked in chapter 3) |
| I / Q | slow time (unlocked in the final chapter) |
| Space / Enter | next line in a cutscene, Tab skips the scene |
| P / Esc | pause menu (Resume, Restart, Settings, Menu), M mute, F11 or Alt+Enter full screen |

Menu: **???** is the story (no spoilers here), **ENDLESS** is a score run, **CONTINUE** resumes your chapter.

Settings (main menu or pause menu): music volume, effects volume, full screen. They are saved in `user://save.cfg`.
If full screen does nothing while you test inside the Godot editor, turn off "Embed Game on Next Play" in the editor's Game tab, or run the exported game: an embedded game window cannot go full screen.

## Where things are
- `scripts/story.gd`: the director. All chapters, cutscenes and dialogue lines (English) live here.
- `scripts/game.gd`: the one scene (HUD, camera, darkness, water). `cinema.gd`: dialogue box, cards, flashes.
- `scripts/runner.gd`: the running part and its penalties. `arena.gd` + `boss_*.gd`: boss fights.
- `scripts/global.gd`: input, music, saving, scene changes. `Global.PORTAL_SCORE` is the score that opens the portal in the prologue.
- `art/`, `audio/`, `shaders/`.

Music: see `MUSIC.md` (how to swap songs, and what is legal to use).

## Credits and licences
- Ninja and ninja girl art: GameArt2D.com free packs (CC0). Other characters and bosses are recoloured or drawn for this project.
- Fonts: Bangers and Nunito (SIL OFL, see `licenses/`).
- Music: composed for this project and rendered with FluidSynth and the FluidR3 GM soundfont (see `MUSIC.md`).
- Soft particle textures, dialogue and button frames, health bars, scenery props (reeds, chains, banners, stones), boss shading shader, scene code and story text: made with Claude (Anthropic) for this project.
- Note: Steam and Google Play ask you to say if AI was used to make content. Answer honestly in the store form.
