# Screenshot set

`make_screenshots.sh` builds a Debug copy of Affability and captures its window in five states, at 2x,
with the window's own shadow and a transparent background. It then puts each window on a plain backdrop
of 2880x1800. The picked colour decides whether the app is light or dark, so there is one picture per
state.

| State | File | Shows |
| --- | --- | --- |
| `warm` | `01-warm.png` | Orange |
| `cool` | `02-cool.png` | Blue |
| `dark` | `03-dark.png` | Dark blue, which makes the app dark |
| `panel` | `04-panel.png` | The color panel next to the history |
| `compact` | `05-panel-narrow.png` | The color panel in a narrow window, where it is at the bottom |

## Quick start

```bash
Scripts/screenshots/make_screenshots.sh

# One state while iterating
Scripts/screenshots/make_screenshots.sh --state dark --skip-frames

# Reuse the last build
Scripts/screenshots/make_screenshots.sh --no-build
```

A run takes about half a minute after the build.

## Elements

`make_elements.sh` exports single parts of the app on a transparent background: colour cards, a column
and a fan of cards from one palette, every code format, the list of codes on its colour, the menu bar swatch
and the app icon in several colours.

```bash
Scripts/screenshots/make_elements.sh
Scripts/screenshots/make_elements.sh --no-build
```

`ColorPicker/Debug/ScreenshotElements.swift` lists the elements and the app draws them with its own
views. To add one, add a line to `elements`. PNGs are trimmed to the object and its shadow. Files that
look the same in light and dark are in `Screenshots/elements/`, the others in `light/` and `dark/`.

## Options

These are for `make_screenshots.sh`; `make_elements.sh` only has `--no-build` and `--help`.

```
--state NAME     Limit to one state; repeatable.
--skip-frames    Skip the versions composed on a backdrop.
--no-build       Reuse the app in SCREENSHOT_DERIVED.
-h, --help       Show the options.
```

| Variable | Default | Purpose |
| --- | --- | --- |
| `SCREENSHOT_OUT` | `./Screenshots` | Output root |
| `SCREENSHOT_DERIVED` | `$TMPDIR/affability-screenshots` | DerivedData and logs |

## Prerequisites

- Xcode and a Retina display.
- Python 3 with Pillow: `python3 -m pip install --user Pillow`.
- Screen Recording permission for your terminal, in System Settings > Privacy & Security.

You can keep using the Mac during a run. The app opens in the background and does not take the keyboard.
The script captures only the app's own window.

## How the states are made

The app reads `AFFABILITY_SCREENSHOT_STATE` at launch. `ColorPicker/Debug/ScreenshotState.swift` holds
the colours for each state. All of it is inside `#if DEBUG`, so a Release build ignores the variable. The
colours are laid over the saved settings in memory and never saved. The script builds with the bundle id
`com.stefkors.ColorPicker.screenshots`, so an installed copy and its settings are not touched, and nothing
is written to the clipboard.

To add a state, add a case to `ScreenshotState` and a line to `STATES` in the script.

## Output

```
Screenshots/
  app-icon-1024.png
  mac/01-warm.png ...
  composed/mac/01-warm.png ...
  elements/color-cards-fan-warm.png, elements/{light,dark}/code-hex.png ...
```

The script stops with an error if the build fails, the app does not show its window, or a capture is one
flat colour.
