# Tuck

A tiny menu bar organiser for macOS. It does one thing: hides the menu bar icons
you do not want to look at, and shows them again when you click.

No Accessibility permission, no Screen Recording permission, no subscription, no
menu bar screenshots being taken every second. Roughly 600 lines of Swift.

```
before   ⚡︎ ☁︎ ⇅ ⌘ ✱ ⏻ ⧉ 🔋 🔊 📶 🕐 12:04
after                    ‹ 🔋 🔊 📶 🕐 12:04
```

## How it works

macOS lays out menu bar icons right to left. Tuck adds an empty status item and,
when collapsed, makes it 10,000 points wide — everything to its left gets pushed
off the edge of the screen. Click the chevron and the spacer shrinks back, so the
icons reappear where they always were.

That is the whole trick. Nothing is drawn over the menu bar and no other app's
icons are touched, which is why it needs no permissions and cannot break when
macOS changes how the menu bar is rendered.

## Requirements

macOS 13 Ventura or later, and Xcode command line tools (`xcode-select --install`).

Full Xcode is not required. It is only needed to build a universal binary; with
the command line tools alone the build produces a binary for your own Mac's
architecture, which is detected automatically.

## Install

```bash
cd Tuck
make install
```

That builds a universal `Tuck.app`, copies it to `/Applications`, and launches it.
A chevron appears next to your clock.

Other targets: `make app` (build only, into `./build`), `make run` (build and run
without installing), `make uninstall`, `make clean`.

The app is ad-hoc signed, so Gatekeeper is happy with it as long as you built it
yourself on the machine you run it on.

## Set it up (30 seconds)

1. Click the chevron so the sections are showing. You will see a small vertical
   handle `▏` in the menu bar.
2. Hold **⌘** and drag that handle to where you want the cut to be.
   * icons **left** of the handle → hidden when collapsed
   * icons **right** of the handle → always visible
3. Hold **⌘** and drag your icons to either side of it.
4. Keep the chevron itself furthest right, nearest the clock.

Positions are remembered by macOS, so this survives restarts.

## Using it

| Action | What it does |
| --- | --- |
| Click the chevron | Show / hide the tucked icons |
| ⌃⌘B | Same, from the keyboard |
| ⌥-click the chevron | Also reveals the always-hidden section |
| Right-click the chevron | Settings menu |

Settings, all in that right-click menu:

* **Hide Again After** — auto-collapse after 5s / 10s / 30s / 1min, or never.
* **Shortcut** — ⌃⌘B, ⌥⌘B, ⌃⌥⌘H, or off.
* **Always-Hidden Section** — adds a second, dotted handle. Icons dragged to the
  left of it stay hidden even when you expand, unless you ⌥-click. Good for
  things you want installed but never want to see.
* **Start Hidden** — collapse on launch.
* **Open at Login** — registers Tuck with macOS login items.
* **Reset Icon Positions** — forgets where you dragged Tuck's own handles.

## Troubleshooting

**No chevron appears.** Almost always another menu bar organiser competing for
the same space — Barbee, Bartender, Ice, Vanilla, Dozer. They work the same way
Tuck does, and whichever one sits further right wins. Quit it, and remove it from
System Settings → General → Login Items so it does not come back on reboot.

If nothing is competing, ask Tuck where macOS put it:

```bash
log show --last 2m --predicate 'process == "Tuck"' --style compact | grep "Tuck:"
```

`placed=false` means macOS found no room at all, which happens when the menu bar
is genuinely full; free a slot and reopen Tuck. Tuck also says so in an alert.

**The icons come back in the wrong order, or the handle is in the wrong place.**
⌘-drag them, or use Reset Icon Positions to put Tuck's own items back beside the
clock.

## Notes

* If the handles come up in the wrong order the first time, ⌘-drag them: the
  chevron belongs furthest right, then the `▏` handle, then the dotted handle.
* The shortcut is registered with Carbon's `RegisterEventHotKey`, which is the
  one API that works system-wide without an Accessibility prompt. If another app
  already owns your chosen combination, Tuck logs it and carries on — pick a
  different one from the menu.
* Nothing is sent anywhere. Settings live in
  `~/Library/Preferences/me.jamestobias.Tuck.plist`.

## Layout

```
Sources/Tuck/
  main.swift               entry point, agent (no Dock icon)
  AppDelegate.swift
  MenuBarController.swift  the status items, hiding logic, and menu
  HotKey.swift             Carbon global shortcut
  Icons.swift              chevron and handles, drawn in code
  LoginItem.swift          SMAppService wrapper
  Preferences.swift        UserDefaults
Resources/Info.plist       LSUIElement bundle metadata
scripts/                   build + install
```
