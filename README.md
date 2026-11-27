# Macmoji

A fast, search-first emoji picker that replaces the macOS one.

- Press **⌃⌘Space** (or **🌐E**) and start typing. Search is already focused.
- Typed `:tada:` already? Press the shortcut and it turns into 🎉 on the spot.
- Typed `:tad` or a name it doesn't know? The picker opens with that search filled in, and your pick replaces the text.
- **↑↓←→** to move, **Return** to insert, **Esc** to close.

It runs in the background with no Dock or menu bar icon.

## Install

Needs macOS 14+ and the Xcode Command Line Tools (`xcode-select --install`).

```sh
curl -fsSL https://raw.githubusercontent.com/Verassitnh/macmoji/main/install.sh | bash
```

Then allow **Macmoji** in **System Settings → Privacy & Security → Accessibility** (the installer opens it for you). It needs that to catch the shortcut, read the `:shortcode:` before your cursor and type the emoji.

If your Globe (🌐) key is set to show emoji, the installer points it at Macmoji too.

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/Verassitnh/macmoji/main/install.sh | bash -s -- --uninstall
```

This removes the app and puts your original emoji shortcuts back.

Emoji data from [gemoji](https://github.com/github/gemoji) (MIT).
