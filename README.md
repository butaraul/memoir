# Mémoir

Lightweight glass-style clipboard history for the macOS menu bar. Swift 6, SwiftUI + AppKit, SQLite.

## Build

Needs the Xcode Command Line Tools (`xcode-select --install`), macOS 14+.

```bash
./build-app.sh && open "build/Mémoir.app"
```

Copy `build/Mémoir.app` to `/Applications` to keep it.

## Use

- **⌘⇧V** anywhere, or click the menu bar icon: open history. Right-click the icon for settings.
- Type to search. **↑/↓** move, **↩** copy (or paste, with Auto-Paste on), **Esc** close.
- **⌘P** pin / unpin, **⌘⌫** delete, **⇥ / ⇧⇥** or **⌘1–7** switch category.
- **Clear** (footer or menu) removes everything except pinned snippets.

Right-click the menu bar icon for **Theme** (System, Aurora, Ocean, Sunset, Forest, Graphite) and **Appearance** (Match System, Light, Dark).
On macOS 26+ the panel is native Liquid Glass and follows the Liquid Glass setting in System Settings; theme tints scale with it.
Mémoir turns on Launch at Login the first time it runs (toggle it in the same menu).

Categories are detected automatically: Text, Links, Code, Email, Colors.
History is kept at `~/Library/Application Support/Memoir/history.sqlite` (newest 500 unpinned + all pinned).
Copies marked concealed by password managers are skipped.

**Auto-Paste** (menu bar, right-click) needs Accessibility permission. Because the app is ad-hoc signed,
macOS may ask again after each rebuild.
