<img src="icon.png" width="96" alt="">

# Quick Write Hands-Free

Hands-free dictation for [quick write](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) in the Claude desktop app on macOS. Quick write has you hold a key while you talk. This small menu bar app lets you lock it on and let go.

| To do this | Press |
|---|---|
| Lock dictation on | Double-tap Fn, or hold Fn and press Space |
| Finish and insert the text | Fn once |
| Cancel | Fn + Esc |

Holding Fn to talk still works as usual.

While dictation is locked on, you can switch apps, type, click, and use Esc or Fn shortcuts. It keeps listening until you press Fn by itself, press Fn + Esc, or lock the screen.

This is an unofficial project, not affiliated with Anthropic. A Claude update could break it, or make it unnecessary.

## Install

You need macOS 14 or later, Xcode or its command line tools (`xcode-select --install`), and Claude Desktop with quick write turned on.

1. In Claude, go to **Settings > Desktop app > Quick write** and set the dictate key to **Fn**.
2. Build and open the app:

   ```sh
   git clone https://github.com/fantomsuj/quick-write-handsfree.git
   cd quick-write-handsfree
   ./build.sh
   open "Quick Write Hands-Free.app"
   ```

3. Allow it in **System Settings > Privacy & Security > Accessibility**. The menu bar icon changes from an exclamation mark to a row of dots.

To start it at login, add the app in **System Settings > General > Login Items & Extensions**.

If Fn opens the emoji picker, set **System Settings > Keyboard > Press 🌐 key to** to **Do Nothing**.

## How it works

When you lock dictation, the app holds back the Fn key's release, so quick write thinks you're still holding it. Your next Fn press lets a release through, and quick write types your text.

Quick write stops by itself after two minutes. To keep going, the app finishes the current stretch at 1:50 and starts a new one. It checks whether Claude is using the microphone to know when to restart, and also restarts if quick write stops early. It holds back each stretch's paste and pastes everything together at the end.

Typing and mouse movement make macOS forget that Fn is held, so while dictation is locked the app keeps setting that state again. Quick write also stops when another modifier key changes, so ⌘, Shift, Option and Control events are labelled as Fn events while locked. Apps still see which modifiers are down, but shortcuts that depend on tapping a modifier by itself may not work until you finish.

## Good to know

- **Long dictation arrives as one text:** it's pasted wherever your cursor is when you press Fn, and also stays on your clipboard. If you cancel, or the screen locks, the stretches already finished are left on the clipboard.
- **Exceptions:** quick write types straight into some apps instead of pasting. The app can't hold that text back, so there it arrives a stretch at a time.
- **Restart gap:** you can lose a word or two during a restart.
- **It keeps listening:** the menu bar icon shows a waveform while dictation is on. Audio goes to Claude the whole time, as with any quick write dictation.
- **Esc:** while locked, a plain Esc goes only to the app in front, so it may not close system overlays such as Spotlight.
- **Privacy:** the app needs to see key presses to work. It makes no network requests and never records keys. During long dictation it reads your dictated text from the clipboard to join it up, and keeps it only in memory. It logs only its own status, such as when dictation locks, and how long before a restart you last clicked or pressed a key (never which key), to `~/Library/Logs/quick-write-handsfree.log`.
- **Rebuilding:** macOS ties the Accessibility permission to the exact build. After a rebuild, run `tccutil reset Accessibility local.quick-write-handsfree`, reopen the app, and allow it again. To avoid that, build with your own signing certificate: `SIGN_ID="Apple Development" ./build.sh`.
- **Other keys:** only Fn is supported for now.

## License

[MIT](LICENSE)
