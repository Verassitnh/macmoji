<img src="docs/icon.png" alt="Macmoji icon" width="128">

# Macmoji

An emoji input method for macOS. Type `:joy:` anywhere and it becomes 😂.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/picker-dark.png">
    <img src="docs/picker-light.png" alt="Macmoji picker showing heart emoji results for the search “heart”" width="426">
  </picture>
</p>

- **Type a shortcode.** `:joy:` turns into 😂 as soon as you type the closing colon.
- **Pick from suggestions.** While you type `:jo`, matches appear under the cursor. Use the arrow keys or Tab to move, Return to insert, and Esc to keep what you typed.
- **Search everything.** Press **⌃⌘Space** to open the picker and search all emoji.
- **Use any keyboard layout.** Macmoji types through your layout: U.S., Colemak, Dvorak or any other. Switch layouts from Macmoji's input menu.

Macmoji is a keyboard input source, like the Japanese or Chinese keyboards. It only ever replaces the shortcode you're typing, so it can't change the rest of your text, and it needs no Accessibility permission.

## Install

Needs macOS 14+ and the Xcode Command Line Tools (`xcode-select --install`).

```sh
curl -fsSL https://raw.githubusercontent.com/Verassitnh/macmoji/main/install.sh | bash
```

The installer selects Macmoji as your input source and keeps the keyboard layout you were using.

## Settings

Open **Macmoji Settings…** from the input menu in the menu bar. There you can:

- Turn shortcode conversion on or off.
- Turn the ⌃⌘Space shortcut on or off.
- Choose your keyboard layout.
- Add a [Jev](https://typesafe.ai) API key for natural-language search, so `:tired_of_meetings` suggests 😩 and ☕. The key is stored in your Keychain.

Macmoji's menu bar icon is the macOS input menu. To hide it, go to **System Settings → Keyboard → Input Sources → Edit…** and turn off **Show Input menu in menu bar**.

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/Verassitnh/macmoji/main/install.sh | bash -s -- --uninstall
```

## Checks

```sh
swift run -c release MacmojiVerify --bend-trace Verification/Trace.bend
bend Verification/PROOF.bend --verdict
swift run -c release MacmojiPanelCheck --quick
```

- **MacmojiVerify** runs the typing engine through every key sequence up to 7 keys long and checks it never changes text outside the shortcode being typed. It also checks the engine gives exactly the same text as the Bend model.
- **Bend proofs** prove the engine's rules for every input. See [Verification](Verification/README.md).
- **MacmojiPanelCheck** drives the real picker panel off-screen through thousands of action sequences. After every step it checks that the panel looks exactly like a freshly drawn one and that every visible emoji matches the model, pixel for pixel. Drop `--quick` for the full run.

Emoji data from [gemoji](https://github.com/github/gemoji) (MIT).
