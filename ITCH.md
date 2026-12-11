# Publishing on itch.io

The GitHub zip is source code. itch.io needs exported builds. The export settings are in `export_presets.cfg`
(Windows, Web, Linux). `build/` is git-ignored.

## Export (after every update)
1. Open the project in Godot 4.7.1. Once only: Editor > Manage Export Templates > Download and Install.
2. Project > Export. Select a preset, untick "Export With Debug", press "Export Project".
   - Windows Desktop -> `build/windows/NinjaRunnerShadowEcho.exe` (the pck is embedded: one file)
   - Web -> `build/web/index.html` (single-threaded, so it needs no special itch setting)
   - Linux -> `build/linux/NinjaRunnerShadowEcho.x86_64`
3. Zip each result: the web zip must have `index.html` at its top level (zip the contents of `build/web`, not the folder).

## itch.io page
- Dashboard > Create new project. Kind of project: Downloadable. Classification: Games.
- Uploads: web zip (tick "This file will be played in the browser"), windows zip (Windows), linux zip (Linux).
- Embed options: 1280 x 720, tick "Fullscreen button", leave "Automatically start on page load" off.
- Pricing: your choice. Genre: Platformer. Add the tags, trailer link and screenshots. Answer the AI-use question honestly.
- Save as Draft, open the page with the preview link, test the browser version and the download, then set Public.

## Updating
1. Change the game, commit, push to GitHub (the source).
2. Export again, zip again.
3. Dashboard > Edit game > upload the new zips (delete the old ones), or use butler:
   `butler push NinjaRunner-ShadowEcho-web.zip yourname/ninja-runner-shadow-echo:web --userversion 1.1`
   (butler sends only the changed parts; one channel per build: web, windows, linux).

## Windows warning
The exe is not code-signed, so Windows SmartScreen may say "Windows protected your PC". Say so on the page:
More info > Run anyway.
