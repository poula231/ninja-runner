# Music: how to change it, and what you can legally use

## How to swap a track (no code needed)
Every track is a file in `audio/`. The game loads them by name, so to replace one:

1. Convert your song to **OGG Vorbis** (ffmpeg: `ffmpeg -i song.mp3 -c:a libvorbis -q:a 5 music_boss.ogg`).
2. Put it in `audio/` with the **same file name** as the slot below, replacing the old file.
3. Open the project in Godot, select the file in the FileSystem dock, open the **Import** tab and tick **Loop** (also set **Loop Offset** if your song has an intro), then press **Reimport**.

| File | Where it plays | Mood to look for |
|---|---|---|
| `music_menu.ogg` | title screen | catchy, medium tempo |
| `music_run.ogg` | prologue run, endless run | fast, driving (Sonic zone act 1) |
| `music_suspense.ogg` | before fights, the twist | tense, low, slow |
| `music_story.ogg` | calm talks with Kira and Sora | warm, quiet |
| `music_boss.ogg` | the first three boss fights | hard and fast (Sonic 2 / Knuckles boss) |
| `music_forest.ogg` | chapter 1 run | mysterious, light percussion |
| `music_lake.ogg` | chapter 2 run | flowing, watery |
| `music_clock.ogg` | chapter 3 run | ticking, mechanical |
| `music_final.ogg` | the Hollow fight and the chapter cards | epic, fast |
| `music_super.ogg` | golden form and the last fight | the most hype track (Doomsday Zone feel) |
| `music_ending.ogg` | ending | hopeful, slow |

Sound effects are the `sfx_*.wav` files in the same folder; replace them the same way.

## What I can't give you: the actual Sonic music
The tracks from **Sonic 1, 2, 3 & Knuckles, CD and Mania** (including the Doomsday Zone music, the last zone of Sonic 3 & Knuckles with Super Sonic) are owned by **Sega and the composers**. The same is true for **Doom** (id Software / Bobby Prince / Mick Gordon) and any other famous game or film song.

- Being famous or "old" does not make them free. There is no royalty-free version of them.
- Remixing, speeding up or re-playing the melody is still using their melody, so it is still covered.
- For a free hobby game on your own PC nobody will chase you. But **Steam, Google Play and YouTube** can reject the game, take it down, or send the money to the owner (YouTube does this automatically with Content ID).
- Your 2-year-old game with Doomsday-style tracks has the same problem if you ever publish it.

## What you can do instead (legal, and still sounds like Sonic)
1. **Free music packs.** Always open the page and read the licence before using a song, and write the author in the credits when the licence asks for it.
   - OpenGameArt.org: search "chiptune", "platformer", "boss". Look for **CC0** (no credit needed) or **CC-BY** (credit needed). Avoid anything marked NC (non-commercial) if you want to sell.
   - Eric Skiff, "Resistor Anthems": fast chiptune (CC-BY, credit him).
   - Juhani Junkala, "Retro Game Music Pack" on OpenGameArt: chiptune (CC0).
   - Kevin MacLeod (incompetech.com): many genres (CC-BY, credit him).
   - FreePD.com: public domain.
2. **Make Sonic-sounding music yourself, for free.** The Sonic sound is the Mega Drive's FM chip. **Furnace Tracker** and **DefleMask** are free programs that emulate that chip. You can write your own fast melody in that style, and everything you make is yours.
3. **Ask a composer.** Fiverr or itch.io composers do "Sonic-style / Genesis FM" tracks for a small price. Ask for a written licence for commercial use.
4. **Keep what is already here.** The current tracks were composed for this project by Claude and rendered with a General MIDI soundfont, so you own them and there is nothing to credit. They sound more "synthetic" than a human composer would.

## Credits
Whenever you add music, add a line in `README.md` (credits section) and in the in-game credits (`_credits()` in `scripts/story.gd`) with: title, author, licence, link.
