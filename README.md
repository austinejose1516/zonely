<img src="packaging/AppIcon-source.png" width="112" alt="Zonely icon">

# Zonely

A simple world clock in the macOS menu bar.

```bash
brew install --cask austinejose1516/tap/zonely
```

No admin rights on your Mac? Add `--appdir=~/Applications`.

Or [download the latest DMG](https://github.com/austinejose1516/zonely/releases/latest).

Needs macOS 26 (Tahoe) or later.

**First launch:** the app is not notarized by Apple, so macOS blocks it the first time. Open System Settings, go to Privacy & Security, and click **Open Anyway**.

## What it does

- Shows your own time and your other places in one small glass panel, with clear Yesterday and Tomorrow labels.
- Shows if it is work time, early, late, night or the weekend in each place. Places at work stand out, and places at night fade.
- Click a place to see its work hours, sunrise and sunset, and the next clock change.
- Set the work hours of each place in 15-minute steps, and its work days. The weekend follows the country at first.
- Move the slider to see every place up to 24 hours back or ahead, in 5-minute steps.
- Click any time to type an exact one, like `3:07 pm` or `15:07`. All other places follow.
- Search a city or country to add a place. The city list is inside the app, so it works with no internet.
- Right-click a place to rename it, remove it, or make it a favourite. Favourites stay on top and show in the menu bar.
- Choose "Edit order" in the ··· menu and drag the places into your own order.
- See the flag of each country next to its name.
- Pick a background: frosted glass, clear glass, solid, or a gradient (Ocean, Dusk, Forest, Rose).
- Light and dark themes, 12 or 24 hour time, a keyboard shortcut, and open at login.

## Build from source

Needs Xcode 26 and `brew install xcodegen`.

- `make run` builds and opens the app
- `make test` runs the tests
- `make dmg` builds the installer file

To release: change the version in `project.yml`, commit, and run `make dmg` on a Mac with the Apple Development certificate. Upload the DMG and its `.sha256` to a new GitHub release. Then put the new version and sha256 in `packaging/homebrew/zonely.rb` and in the Homebrew tap.

City data: [GeoNames](https://www.geonames.org) (CC BY 4.0).
