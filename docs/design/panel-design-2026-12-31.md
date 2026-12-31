# Zonely: main panel design

Status: approved by Austine on 2026-12-31. Built in Swift.

Mockups, all in `docs/design/options/`:

- `panel-3-2026-12-31.html`: the first panel
- `add-place-2026-12-31.html`: add a place
- `panel-4-2026-12-31.html`: what is important. Picked: Strong and faded, Three lines, Soft label
- `panel-5-2026-12-31.html`: spacing and details. Picked: More air, Small labels, 360 wide
- `panel-6-2026-12-31.html`: work hours. Picked: Drag the ends, Day buttons
- `panel-7-2026-12-31.html`: order and flags. Picked: Edit order in the ··· menu, handle in place of the sun or moon, small flag before the name
- `menu-bar-2026-12-31.html`: pinned places in the menu bar. Picked: Thin lines, Small am / pm, No sign

## Goal

A simple world clock in the menu bar. It does two jobs: a quick look at a time, and finding a time for a call. It works like Clocker, but it is easier to read and takes less height.

## Layout, top to bottom

The panel is 360 points wide and about 550 high with 7 places.

1. **Your time.** Its own box with a soft background. Sun or moon, flag, name (17 points), house icon and date (13 points) on the left. Time on the right at 34 points. The sun or moon and the name line up with the rows below. When the day is Yesterday or Tomorrow, the date is short ("Fri 1") so the label fits.
2. **Other places.** One row each, 48 points high, with 8 points between them. Favourites come first, in their own box, with bigger text.
   - Left: sun or moon, flag, name and the part of the day. Below: the day label and the hour difference.
   - Right: the time at 22 points. Nothing sits under it.
3. **Slider.** Shows "Now", or for example "+14h 30m from now" with a Back to now button.
4. **Buttons.** Add place on the left, More (···) on the right.

## Spacing

- All text, icons and the slider line up 20 points from the sides.
- The box and the row highlight sit 8 points from the sides, with 12 points of padding inside.
- There are 8 points between the box, the list and the slider.

## Rules

- **Day label:** a soft grey label with an arrow, "‹ Yesterday" or "Tomorrow ›". Today has no label. A day further away shows its date.
- Yesterday and Tomorrow are counted from the real today at your local place, also when the slider moves.
- **Day or night:** a sun or moon icon, from the real sunrise and sunset. Colour is never the only sign.
- **Part of the day:** Work, Early, Late, Night (10 pm to 6 am) or Weekend. From 5 am, the night ends as soon as the sun is up. Before 5 am it is always night, also in a bright summer. Work has a green dot and full-strength text. Early, Late and Weekend are a little softer. Night fades.
- **Details:** a click on a place opens three small, light lines. One place is open at a time.
  - Work: the hours, the days, and the time left or the time until work starts.
  - Sun: sunrise, sunset and the hours of light on that day.
  - Clocks: the next clock change, and the hour difference after it.
- **Work hours:** a click on the hours opens the editor. Drag the start or the end of the bar in 15-minute steps, or use the ← → keys. The day buttons turn a work day on or off. One work day always stays. "Back to usual hours" removes the changes.
  - The usual hours are a guess: 9 to 5, and other hours for a few countries in `WorkDay.swift`. We found no reliable list.
  - The weekend of each country comes from macOS. India is set to Saturday and Sunday, because macOS lists only Sunday.
- **Sunrise and sunset in your own box:** the next one replaces the date when the mouse is over it.
- **Slider:** 24 hours back and 24 hours ahead. It stops every 5 minutes of your local time. The ← → keys move it 5 minutes. A slow drag moves about half as far, because 1 point is about 10 minutes at normal speed. The time you set stays fixed until you go back to now.
- **Exact minute:** click the time of any place and type. The first digit replaces the old time. All places change while you type. The pencil next to "Now" does the same for your own time. Return sets it, Esc cancels, and ↑ ↓ move 1 minute. A click outside the box also closes it: it keeps a valid time, or goes back to the old one.
  - It accepts 3pm, 3:07 pm, 307pm and 15:07.
  - It always means the next time the clock of that place shows it. At 9:39 am, "8 am" means tomorrow. Without am or pm, "3" means the next 3 o'clock.
  - If the time is not valid, the box gets a coloured edge and a tip: "Try 3:07 pm or 15:07".
- **Time format:** 12-hour with small am and pm. A switch in More changes it to 24-hour.
- **Order:** More has "Edit order". Each place then shows three lines in place of the sun or moon. Drag them, or use the ↑ ↓ keys. A place moves only inside its own group, so favourites stay on top. Done, Esc or closing the panel ends it. Undo works for 8 seconds.
  - A drag while sorted by name or time keeps the order on the screen and changes the sort to "My order".
  - "My order" is saved as "Order added", its old name. Another saved word would reset the settings of older versions.
- **Flags:** the emoji flag of the country, before the name. It fades at night with its place. In the menu bar the flag replaces the name. Two favourites in one country show the flag and the name.
- **Theme:** light and dark. It follows macOS at first. A switch in More sets it to Same as macOS, Light or Dark.
- **Background:** a choice in More. Each one has a light and a dark look.
  - Frosted glass is the default. It hides most of the desktop, because clear glass made the text hard to read.
  - Clear glass is the look of version 0.3.0. Solid shows nothing of the desktop.
  - Ocean, Dusk, Forest and Rose are gradients. A test checks that small text has a contrast of at least 4.5 on them.
- **Motion:** the window never changes size while it is open. Only the glass grows, so it stays smooth. A click next to the glass closes the panel.
- **Look:** the whole panel is frosted glass. The desktop shows through as soft colour, not as clear shapes. Your time sits on a lighter glass box. The slider knob and the Add place button are glass too.
- **Easy to read first:** the text must stay clear on any desktop, also light glass on a dark desktop and dark glass on a light one. If "Reduce transparency" is on in macOS, the panel uses a solid background.

## Add a place

It happens inside the same panel. No new window.

1. Click Add place, or press ⌘N. A search box takes the place of the list and the slider. Your time stays at the top. With 7 places, the panel height does not change.
2. Type a city or a country. Before you type, six common cities show. Each result shows the city, the region, the time there, and the day label or hour difference.
3. Press Return or click a result. The list comes back with the new place at the end. The row flashes once and fades in about 1.5 seconds, so it does not look selected. An Undo button stays for 8 seconds.

- ↑ ↓ move in the results. Esc or Cancel goes back.
- Accents do not matter: "san jose" also finds San José in Costa Rica.
- A place you already have shows a check mark and cannot be added again. If you renamed it, the result says so: "Added as Ireland".
- No result: "No place found", with a tip to check the spelling or type the country.
- The place gets the city name. Right-click to rename it.
- The city list is inside the app, so search works with no internet.

## Other functions

- Right-click a place: rename, favourite, remove.
- A favourite place stays on top, and its time shows in the menu bar.
- **Menu bar:** each favourite shows its flag and time, with a small am or pm and a thin line between places. The icon shows only when there is no favourite.
- **Menu bar icon:** a small timeline. Three short bars that start at different times, with a line for now. One colour, so macOS can make it black or white to fit the menu bar.
- More holds: edit order, sort (my order, time difference, name), 12 or 24 hour, theme, background, keyboard shortcut, open at login, Quit.
- Your local place follows the time zone of the Mac.

## Approaches

| Approach | Good | Not good |
|---|---|---|
| Glass lens over day lanes, sky, ring, four boxes | New, strong for planning | Too much to learn |
| **Clean list (picked)** | Simple, familiar, nothing to learn | Less visual help for planning |
| One-line list | Shortest | Hides the hour difference |
| List with day bars | Better for planning | Busier |

## Not now

Work hours that overlap, a search for the best meeting time, copy in a Slack format, public holidays, work hours for your own place, and a longer slider range.

Not planned: a button that copies all times, a pin to keep the panel open, text size, calendar and meetings, reminders, iCloud sync, export and import, and a desktop widget.

## To check when we build

- The source of the city list. It needs name, region, time zone and position. GeoNames is one option, and it asks for a credit line in the app.
- Sunrise and sunset need one city for each place. The mockup uses Kochi, Dublin, Bogotá, Paris, Beijing, Colombo and San Jose (California).
- The mockup only copies the glass look in a browser. Compare the real macOS 26 glass with it, and check the small grey text on light and dark desktops.
- With many places, the list scrolls. Your time, the slider and the buttons stay in place.
