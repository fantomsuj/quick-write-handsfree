<img src="icon.png" width="96" alt="">

# Quick Write Hands-Free

Hands-free dictation for [quick write](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) in the Claude desktop app on macOS. Quick write has you hold a key while you talk. This small menu bar app lets you lock it on and let go.

| To do this | Press |
|---|---|
| Lock dictation on | Double-tap Fn, or hold Fn and press Space |
| Finish and insert the text | Fn once |
| Cancel | Esc |

Holding Fn to talk still works as usual.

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

3. Allow it in **System Settings > Privacy & Security > Accessibility**. The menu bar icon changes from a crossed-out mic to a plain one.

To start it at login, add the app in **System Settings > General > Login Items & Extensions**.

If Fn opens the emoji picker, set **System Settings > Keyboard > Press 🌐 key to** to **Do Nothing**.

## How it works

When you lock dictation, the app holds back the Fn key's release, so quick write thinks you're still holding it. Your next Fn press lets a release through, and quick write types your text.

## Good to know

- **Time limit:** dictation finishes at 1:55, just before quick write's own two-minute limit.
- **Privacy:** the app needs to see key presses to work. It makes no network requests and never records keys. It logs only its own status, such as when dictation locks and unlocks, to `~/Library/Logs/quick-write-handsfree.log`.
- **Rebuilding:** macOS ties the Accessibility permission to the exact build. After a rebuild, run `tccutil reset Accessibility local.quick-write-handsfree`, reopen the app, and allow it again.
- **Other keys:** only Fn is supported for now.

## License

[MIT](LICENSE)
