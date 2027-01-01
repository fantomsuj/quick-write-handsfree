<img src="icon/icon.png" width="96" alt="">

# Quick Write Hands-Free

Hands-free dictation for [quick write](https://support.claude.com/en/articles/18981055-use-quick-write-in-claude-desktop) in the Claude desktop app on macOS. Quick write has you hold a key while you talk. This small menu bar app lets you lock it on and let go.

| To do this | Press |
|---|---|
| Lock dictation on | Double-tap Fn, or hold Fn and press Space |
| Finish and insert the text | Fn once |
| Cancel | Esc |

Holding Fn to talk still works as usual.

While dictation is locked on, you can switch apps, type, click, and use Fn shortcuts. It keeps listening until you press Fn by itself, or press Esc. It also stops if the screen locks or the Mac goes to sleep.

A small panel at the top of the screen shows how long you've been heard and which keys finish and cancel, and a quiet sound plays when dictation locks. You can turn off the sound and the panel in the app's menu.

If quick write stops early, such as when you click into another app, the app restarts it and keeps the words you'd already said. The panel tells you how many it kept, and when you finish, everything is joined into one text. **Copy Last Dictation** in the menu has it too, in case it doesn't land where you wanted.

This is an unofficial project, not affiliated with Anthropic. A Claude update could break it, or make it unnecessary.

## What the icon means

The status comes from what the app can check, not from what it last asked quick write to do. The first line of the menu says the same thing in words.

| Icon | Meaning |
|---|---|
| Waveform | Dictation is locked on and Claude's microphone is on |
| Pause sign | You're **not** being heard: quick write is starting or restarting, or the last text is on its way |
| Dots | Ready. Dimmed if Claude isn't open |
| Exclamation mark | It needs permission, Claude's quick write settings need changing, or dictation stopped without you asking. Open the menu to see why; closing the menu clears it |

It reads Claude's settings file to see whether quick write is on and set to Fn. If a Claude update changes that file, it shows no warning. It can't check whether Claude is using the microphone for quick write or for something else.

## Set it up

The easiest way is to give this to a coding agent that can run commands on your Mac, such as Claude Code:

```text
Set up https://github.com/fantomsuj/quick-write-handsfree on my Mac by following its README. Walk me through any settings I have to change myself.
```

Or do it yourself. The app is built on your Mac, so there's nothing to download but the code.

You need macOS 14 or later, Apple's command line tools (`xcode-select --install`), and the [Claude desktop app](https://claude.com/download) on a plan that includes quick write.

**1. Set up quick write in Claude** (only you can do this part)

1. In Claude, go to **Settings > Desktop app > Quick write** and turn on **Dictate anywhere**. Allow Accessibility and Microphone access when asked.
2. Set the dictate key to **Fn**. This app only works with Fn, and quick write normally uses Right Command.
3. In **System Settings > Keyboard**, set **Press 🌐 key to** to **Do Nothing**, so Fn doesn't also open the emoji picker.
4. Test it before going on: click in a text field, hold Fn, say something, and let go. Your words should appear.

**2. Build and open this app** (an agent can do this part)

```sh
git clone https://github.com/fantomsuj/quick-write-handsfree.git
cd quick-write-handsfree
./build.sh
ditto "Quick Write Hands-Free.app" "/Applications/Quick Write Hands-Free.app"
open "/Applications/Quick Write Hands-Free.app"
```

**3. Allow it and try it** (only you can do this part)

1. Allow the app in **System Settings > Privacy & Security > Accessibility**. It needs this to see the Fn key. The menu bar icon changes from an exclamation mark to a row of dots, and `~/Library/Logs/quick-write-handsfree.log` ends with `status: Ready`.
2. Double-tap Fn and talk. The icon becomes a waveform. Press Fn once to finish.

To start it at login, add it in **System Settings > General > Login Items & Extensions**. To update it, quit the app, run `git pull`, and repeat step 2. You'll probably have to allow it again: see **Rebuilding** below.

### If something isn't working

Click the menu bar icon first: the top line says what the app thinks is happening.

| Problem | Try |
|---|---|
| "Claude's microphone never came on" | Check that holding Fn works without this app (step 1.4) |
| Exclamation mark, though you allowed Accessibility | Remove the app from the Accessibility list with **–**, then open it again and allow it |
| Double-tapping does nothing | Tap faster, or hold Fn and press Space. Claude has to be open |
| Fn opens the emoji picker or Apple's dictation | Change the settings for 🌐 and Dictation in **System Settings > Keyboard** |
| No text appears | Quick write doesn't type into terminals or password fields. Check whether the text is on your clipboard |

Still stuck? [Open an issue](https://github.com/fantomsuj/quick-write-handsfree/issues) with your macOS and Claude versions and the last lines of `~/Library/Logs/quick-write-handsfree.log`. The log never contains what you said or which keys you pressed.

To uninstall, quit the app from its menu, move it to the Trash, and remove it from the Accessibility list.

## How it works

When you lock dictation, the app holds back the Fn key's release, so quick write thinks you're still holding it. Your next Fn press lets a release through, and quick write types your text.

Quick write stops by itself after two minutes. To keep going, the app finishes the current stretch at 1:50 and starts a new one. It checks whether Claude is using the microphone to know when to restart, and also restarts if quick write stops early. It holds back each stretch's paste and pastes everything together at the end.

When quick write stops early, it throws away what you said instead of pasting it. So while you talk, the app reads the live words in quick write's own panel, using the Accessibility permission it already has. The panel shows only the last 30 words, so the app works out the rest from how each look overlaps the one before. After a planned restart, it waits for quick write to deliver the text before starting again, because starting too soon makes quick write drop it.

Typing and mouse movement make macOS forget that Fn is held, so while dictation is locked the app keeps setting that state again. Quick write also stops when another modifier key changes, so ⌘, Shift, Option and Control events are labelled as Fn events while locked. Apps still see which modifiers are down, but shortcuts that depend on tapping a modifier by itself may not work until you finish.

## Good to know

- **Long dictation arrives as one text:** it's pasted wherever your cursor is when you press Fn. Quick write may add the last part separately, right after it. If you cancel, the screen locks, or the Mac goes to sleep, the stretches already finished are left on the clipboard.
- **Not fully tested:** joining long dictation into one text hasn't been confirmed in everyday use yet. If yours arrives in pieces, please open an issue.
- **Exceptions:** quick write types straight into some apps instead of pasting. The app can't hold that text back, so there it arrives a stretch at a time.
- **Restart gap:** you can lose a word or two during a restart, including the last word or so before an interruption.
- **Words kept after an interruption:** these are quick write's live words, so they skip its final clean-up. This needs live words turned on in Claude's quick write settings, as they are by default.
- **It keeps listening:** dictation stays on until you stop it. Audio goes to Claude the whole time, as with any quick write dictation.
- **Esc:** while locked, Esc always cancels dictation, even if you meant it for the app in front. That app may get the Esc too.
- **Privacy:** the app needs to see key presses to work. It makes no network requests and never records keys. It reads Claude's settings file, but uses only the two quick write settings in it. While dictation is locked it reads your words from quick write's panel, and from the clipboard during long dictation, to join them up. It keeps them, and your last dictation for the menu, only in memory. It logs its status, a summary of each locked dictation (how long it was locked and listening, how many restarts, and how many words were kept), when quick write pastes (never the text), and how long before a restart you last clicked or pressed a key (never which key), to `~/Library/Logs/quick-write-handsfree.log`.
- **Rebuilding:** macOS ties the Accessibility permission to the exact build. After a rebuild, run `tccutil reset Accessibility local.quick-write-handsfree`, reopen the app, and allow it again. To avoid that, build with your own signing certificate: `SIGN_ID="Apple Development" ./build.sh`. Add `SKIP_TESTS=1` to build without running the tests.
- **Other keys:** only Fn is supported for now.

## Code layout

- `core/` decides things and makes no system calls, so `test/` can cover it. `Status.swift` turns facts into the status, and is the only way to get one.
- `mac/QuickWrite.swift` holds what the app assumes about how quick write behaves. If a Claude update breaks something, start there.
- `mac/Delivery.swift`, `core/Relay.swift` and `core/Pieces.swift` are what take dictation past two minutes.
- `mac/LivePanel.swift` and `core/LiveWords.swift` keep your words when quick write stops early.
- `mac/App.swift` connects them, and `icon/` draws the app icon.
- `release.sh` makes the signed and notarized `.dmg`. It needs a Developer ID certificate.

## License

[MIT](LICENSE)
