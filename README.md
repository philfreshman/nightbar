<p align="center">
  <img src=".github/assets/icon.png" width="128" height="128" alt="Nightbar icon">
</p>

<h1 align="center">Nightbar</h1>

<p align="center">
  <strong>A black menu bar for macOS.</strong><br>
  White icons on solid black by default, on any wallpaper. The notch disappears into the black bar, and your wallpaper stays untouched.
</p>

<p align="center">
  <a href="https://nightbar.app">nightbar.app</a> ·
  <a href="#install">Install</a> ·
  <a href="https://github.com/philfreshman/nightbar/releases">Releases</a>
</p>

<p align="center">
  <img src=".github/assets/demo.gif" width="830" alt="A Mac desktop with a violet wallpaper. The cursor opens the Nightbar menu and switches Nightbar on: the menu bar turns black with white icons and the notch disappears. Then it switches on rounded corners below the bar, and switches Nightbar off again.">
</p>

## Why Nightbar

- **Readable at a glance.** White icons on solid black by default, or your choice of background and text colours.
- **The notch blends in.** With a black bar, the cut-out disappears into one clean edge.
- **Your wallpaper stays yours.** Never edited or replaced. Turn Nightbar off and it is all back.

## How it works

Nightbar puts a black strip behind the menu bar, just above the wallpaper. macOS sees black behind the bar and draws it black with white icons.

On a light wallpaper, macOS may still tint the bar grey and draw black text, and with Reduce Transparency on it paints the bar a solid grey. A see-through layer over the menu bar remaps that background and text to the chosen colours; clicks pass straight through it. This layer uses private Core Animation parts, so a future macOS may break it; the strip keeps working either way.

Works on every display and in every Space. Full-screen apps are left alone.

## Settings

Open **Colours…** from the Nightbar menu to set the light and dark menu bars separately. Nightbar follows the menu bar appearance macOS chooses from the wallpaper; with Reduce Transparency on, it follows the system's Light or Dark Mode instead. The colours change as you edit them. **Automatic Text Colour** picks whichever of black or white has higher contrast; turn it off to choose your own text colour. **Reset to Black** restores the default black bar and automatic white text for that appearance.

The Nightbar menu also lets you turn Nightbar on or off, round the corners and launch at login.

## Limitations

- Coloured status icons are recoloured too.
- A non-black background makes the notch visible.
- Colours are saved in sRGB; colours outside that gamut, including some Display P3 colours, are clipped to it.
- Nightbar uses measured macOS greys for the menu bar. If macOS changes those greys, the displayed colour may differ from the one you picked.

Automatic text contrast is calculated for the chosen sRGB colours. The black and white contrast ratios against any background multiply to 21, so the better one is always at least √21 (about 4.58:1), above the WCAG 4.5:1 threshold. A manually chosen text colour has no such guarantee.

## Install

[Download Nightbar.dmg](https://github.com/philfreshman/nightbar/releases/latest/download/Nightbar.dmg), open it and drag Nightbar to Applications. Nightbar is signed and notarized by Apple, so macOS opens it without a warning.

Or install it from Terminal. This puts Nightbar in Applications and opens it:

```bash
curl -fsSL https://nightbar.app/install.sh | bash
```

Needs macOS 14 or later.

## Development

Needs macOS 14+ and Xcode 26+.

```bash
swift test
```

```bash
./scripts/build-app.sh && open build/Nightbar.app
```

Branches, the website and releases are covered in [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT with the [Commons Clause](https://commonsclause.com/). You may use, change and share Nightbar, but not sell it, or a product or service whose value comes mainly from it, without written permission from Phil Freshman. Version 1.0.1 and earlier were released under plain MIT. See [LICENSE](LICENSE).
