# Attainment

Byrth's PointWatch, renamed Attainment (after the old Attainment plugin PointWatch's text copied) and redrawn with [nui](https://github.com/jintawk/nui) so it sits in a real game
window: the frame in your chosen window style, the game's fonts, and HP/MP-style gauges for each
kind of point. Everything PointWatch tracked is still tracked the same way.

**Author:** Valdimar @ Phoenix, from PointWatch by Byrth  **Version:** 1.26 (test version)
**Commands:** `//att`, `//attainment`

> Status: test version. It runs in game; newer parts are checked against a mock of Windower and nui
> before they reach a live client. If the window looks wrong, `//att ui` says what nui is doing;
> `//att ui text` goes back to the old text box.
>
> **Update check:** a few seconds after you log in, Attainment checks GitHub and says in chat whether
> you're up to date or a newer version is out.

## The window

```
+------------------------ Attainment  DRG99/SAM49 ---+
| Merits   12.88 / 30               5.4k / hr        |
| [==============================         ]          |
| Job Pts  287.70 / 500             10k / hr        |
| [=====================                  ]          |
| ML 4     5,000 / 15,122           2.4k / hr        |
| [==========                             ]          |
| Sparks 45,210                  Accolades 12,345    |
+----------------------------------------------------+
```

- **Your jobs are in the frame's title**, like GearLens (`Attainment  WAR99/NIN53`), so there's no
  separate header row. The **`-` button** in the top-left corner (always shown) minimizes it to the small
  window below.
- **A gauge per kind of point**, with its count and the hourly rate (10-minute window, as before), e.g.
  `35k / hr`. A capped row says `capped`. After 2 minutes with no gain the rate is dimmed, so you can
  see it's out of date.
  While you're level-synced the ML row reads `ML 20 (sync)`. Merits and Job Points turn blue at their cap, like the old text.
  - Below 99 the EXP row shows and the Merits row shows your LP instead of the rate.
  - At 99 the EXP row hides; the Merits row shows the rate (limit points count toward it).
- **Sparks and Accolades** on the last line (blue when capped); `//att roe hide` hides it,
  `//att roe show` brings it back.
- **In Dynamis:** the time left (green, yellow under 10 minutes, red under 5) with a gauge, and
  the five granules of time as coloured squares (Crimson, Azure, Amber, Alabaster, Obsidian). Dynamis -
  Divergence ([D]) zones have neither, so they show like any other zone.
- **In Abyssea:** when you first enter, the 5 minutes you have to get Visitant Status before you're
  sent out, counted down to the second (`Get Visitant 4:32`, red in the last minute); once the game
  gives your visitant time, that time left (same colours as Dynamis). All seven lights as gauges against their
  caps (Pearlescent 230, Azure/Ruby/Amber 255, Ebon/Golden/Silvery 200). They start at 0 each
  visit, since the game clears your lights when you leave.
- **Two layouts for Dynamis / Abyssea** (1.21): `//att layout stack` (the default) puts that section
  under the rows; `//att layout side` puts it in a column on the right, with a line between the two, so the
  window is wider but no taller than the rows. `//att layout` alone switches. Outside Dynamis and Abyssea
  both look the same.

  ```
  +-------------------------- Attainment  WAR99/NIN53 ---+
  | Merits  75.00 / 75   capped | Abyssea        Time 74m |
  | [=========================] | Pearl    55  Azure    0 |
  | Job Pts 500.00 / 500 capped | Ebon      1  Ruby    24 |
  | [=========================] | Gold      0  Amber  184 |
  | ML 20   36,050 / 109,112    | Silver    0             |
  +------------------------------------------------------+
  ```
- **Hover box:** put the mouse over a row for its details in a game window by the mouse: progress,
  rate, how many points are left to the next level / merit / JP / ML, this
  session's total, the number of gains and the average per gain, and your best rate. When the
  window is collapsed, hovering it shows every row in one box. `//att hover off` turns it off.
- **Minimized** (1.22, framed again in 1.25): a small game window with the same frame and title
  (`Attainment  WAR99/NIN53`) and one line of short labels, each number in its row's gauge colour:
  - elsewhere `Me 12.88  JP 287.7  ML 20` (Merits green, Job Points purple, Master Level orange, blue
    when capped; `E 36%` too below 99, `ML 20 sync` while level-synced);
  - in Abyssea the time and your seven lights in their colours, in the game's order (Pearlescent, Ebon,
    Golden, Silvery, Azure, Ruby, Amber): `27m  55 1 0 0 0 24 184`, or `V 4:32` while you still need
    Visitant Status;
  - in Dynamis the time and the granules in their colours: `1:10:00  O X O X X`.

  The **`+` button** at its right end opens the full window again (like PREMAforge's and Nexus's small
  bars). Hover the rest of it for everything in one box (lights named, out of their caps), and drag
  it like the window (they share one spot: the window opens
  with its top-left corner where the small one is). Docked, it sits against GearLens the same way.

**Drag** the window anywhere by holding the left mouse button on it; the spot is saved per
character. `//att lock` stops it from being dragged (the `-` / `+` buttons still work, and
clicks on the window still don't reach the game); `//att unlock` frees it again. The first time, it opens where your old text box was. Clicks on the window don't reach
the game. It hides while zoning and during cutscenes, and follows the game's UI scale (twice as big
on a 4K screen with a 1920 UI), times `size` percent (85% by default).

**Sharp text (1.15):** the game's body font is a pixel bitmap drawn without smoothing, so it's only
sharp when every font pixel covers a whole number of screen pixels. At 85% of 2x (1.7x) some pixels
came out two wide and some one, which made the text look uneven. With `crisp` on (the default) the
scale is snapped to the nearest whole number, 2x on a 4K screen with a 1920 UI, and the layout is
tighter (less padding, slimmer gauges, 16-pixel lines) so the window is about the same size as before.
`//att crisp off` goes back to exactly your `size`.

Text is ASCII only (the game font nui uses has nothing else).

## Docking to GearLens

Attainment can stick to an edge of the GearLens panel (GearLens 1.2 or later) and move with it:

- **Drag it against GearLens:** bring an edge of Attainment within a few pixels of an edge of the GearLens panel
  and it snaps flush and docks. Above or below, it also takes GearLens's width, so the two read as one block.
- **Or by command:** `//att dock gearlens` (above), or `//att dock gearlens bottom|left|right`, or just
  `//att dock top|bottom|left|right`.
- **Once docked**, dragging GearLens drags Attainment with it, and Attainment re-fits when GearLens changes size
  (cards added, columns, `//gl scale`). Drag Attainment away from GearLens, or `//att dock off`, to undock.
- `//att lock` keeps it from being pulled off by accident; `//gl lock` locks GearLens.
- If GearLens is hidden (a cutscene) or unloaded, Attainment stays where it was, and docks again when GearLens is
  back. Either addon can be loaded or reloaded first; they find each other within a few seconds.
- **GearLens's hover box stays on top** (1.6, with GearLens 1.3). nui draws each addon in the order it was
  loaded, not by layer, so Attainment would cover the box; instead GearLens says where the box is and Attainment
  leaves a hole there. `//att dock popups off` turns this off.
- **Docked, Attainment is drawn on top of GearLens** (1.11, with GearLens 1.8), so its title isn't covered
  by GearLens's edge. nui draws addons in the order they joined it, and a joining addon takes the lowest free
  place. So when Attainment docks to a GearLens that's drawn after it, Attainment leaves nui, GearLens leaves
  and joins again (taking the lower place), and Attainment joins after it. Both windows blink once, when you
  dock (and again if GearLens is reloaded into a later place; at most once every 30 seconds).
  `//att dock ontop off` turns this off.
- If that can't be done (`ontop off`, or an older GearLens), GearLens leaves a gap in its bottom edge where
  Attainment's title is instead (1.10, needs GearLens 1.7 or later).
- `//att dock width off` keeps Attainment's own width; `//att dock snap off` stops dragging from docking it;
  `//att dock gap <n>` leaves space between the frames (a negative number overlaps them).

How it works: Attainment sends `//gl dock hello att`, and GearLens answers with `//att dock host ...` (its panel's
edges in screen pixels) whenever the panel changes, plus every 5 seconds. Nothing is sent to GearLens unless
Attainment is docked or was loaded in the last minute (or you start dragging it), and while docked it only
calls when GearLens has gone quiet: every 10 seconds for a minute, then once a minute.

## Nexus

Attainment carries `nexus_client.lua` (1.19), so Nexus (`//nx`) can manage it: Nexus's panel
lists it with Show / Hide, Lock / Unlock, its pin, Reload and Unload, and Nexus decides which window nui
draws on top where Attainment overlaps another nui addon (the lower one, so its title shows; the one
under the mouse after a moment, so its hover box isn't hidden). Attainment tells Nexus where its window
and hover box are whenever they change.

While Nexus is ordering the windows, Attainment's own ways of staying readable next to GearLens are off:
it doesn't leave and rejoin nui to get on top, and it doesn't ask GearLens for a gap for its title. Nexus
does that job without anything blinking. Without Nexus loaded, those work as before, and Attainment sends
Nexus nothing.

## Install

1. Copy the `Attainment` folder into `Windower4/addons/`. It's a separate addon from PointWatch:
   unload PointWatch (`//lua u pointwatch`, and take it out of your `init.txt` / autoload) so the
   two don't both run.
2. The DLL comes ready built in `libs/_attainment.dll`. If Attainment is already loaded when you copy
   the folder over it, unload it first (`//lua unload attainment`): Windows won't let a loaded DLL be
   replaced. You only need to build it yourself (below) if you change `plugin/`.
3. In game: `//lua load attainment`.

The first time it loads, Attainment copies `addons/pointwatch/data/settings.xml` (your text box
spots and strings, per character) into its own `data/` folder. PointWatch's files aren't changed.

**Without the DLL** Attainment still works: it uses the original text box and says so in chat.

## Building the DLL

nui is a C++ library compiled into this addon's own DLL. The source is in `plugin/`:
`AttainmentModule.cpp` plus `plugin/nui/`, an unchanged copy of nui 1.2.10. You need MinGW-w64 for
**32-bit** Windows (the game is 32-bit).

1. Install MSYS2 from [msys2.org](https://www.msys2.org/), open **MSYS2 MINGW32** and run
   `pacman -S mingw-w64-i686-gcc`. On Linux or WSL: `sudo apt install g++-mingw-w64-i686`.
2. Unload the addon if it's loaded (`//lua unload attainment`): the game locks a loaded DLL.
3. Double-click `plugin/build.bat` (it expects MSYS2 in `C:\msys64`; set `MSYS2_ROOT` otherwise),
   or in MSYS2 MINGW32 run `sh /c/path/to/Windower4/addons/Attainment/plugin/build.sh`.

It prints `built libs/_attainment.dll`. Other nui addons (PREMAforge, EmpyForge) can run at the
same time: they share one hook and one copy of the game's art.

## Commands

| Command | Does |
| --- | --- |
| `show` / `hide` / `toggle` | Turn the window on or off |
| `min` | Minimize to the small window, or open it again (same as the `-` / `+` buttons) |
| `layout [stack\|side]` | Dynamis / Abyssea section under the rows (default), or in a column on the right with a line between; alone: switch |
| `hover [on\|off]` | The hover box with a row's details (or every row when collapsed) |
| `roe [show\|hide]` | Show or hide the Sparks / Accolades line (`roe` alone flips it) |
| `section <name> [on\|off\|auto]` | Rows: `xp` (default `auto`: below 99 only), `merits`, `jp`, `ml`, `currency` (Sparks/Accolades), `zone` (the Dynamis/Abyssea part). `section` alone lists them |
| `size <50-200>` | Window size in percent: frame, text and gauges together (default 85) |
| `width <pixels>` | Window width (default 260; it grows when text needs it) |
| `spacing <16-24>` | Pixels per line (default 17) |
| `top <6-40>` | Space between the frame's top edge and the first row (default 18) |
| `scale [ui\|one\|<n>]` | `ui` (default) the game's window size, `one` 1:1 screen pixels, or a number like `1.5` |
| `pos <x> <y>` | Window position in UI units (or drag it); works while locked |
| `dock gearlens [top\|bottom\|left\|right]` | Stick to that side of GearLens (or drag it against GearLens). `dock` alone says how it's docked |
| `dock off` | Undock (the window stays where it is) |
| `dock width\|snap\|popups\|ontop [on\|off]` / `dock gap <n>` | Match GearLens's width when above / below it; snap when dragged near; GearLens's hover box on top; drawn on top of GearLens when docked; space between the frames |
| `lock [on\|off]` / `unlock` | Stop the window from being dragged / allow it again. `lock` alone flips it |
| `ui` | How it's drawing now and nui's status (what to report if it looks wrong) |
| `ui text` / `ui nui` | Switch to the old text box / back to the game window (reloads) |
| `reset` | Clear the counters and rates |
| `reload` / `unload` | Reload or unload the addon |
| `help` | This list in chat |

The text box commands (`font`, `size`, `color`, `bg_color`, `bg_transparency`, `pad`, `alpha`...)
still work and apply to the text box (`size` is the window size while the nui window is in use,
and the font size in text mode). In text mode the `strings` in `settings.xml` work exactly
as before (see the original values list below).

## Settings

`data/settings.xml` gets a `<nui>` block: `ui`, `visible`, `collapsed`, `title`, `size`, `width`, `spacing`, `top`, `crisp`, `hover`, `dock`,
`scale`, `hide_in_cutscene`, `locked`, `pos`, and `sections`. The old `strings` and `text_box_settings` are
untouched and still used by the text box.

## Fixed from PointWatch

- **EP never went up between 0x061 packets:** Exemplar Point gains were logged for the rate but not
  added to `ep.current`. They are now.
- A Master Level whose EP requirement isn't in the table broke the display (`nil` in
  `string.format`); it keeps the last known level now.
- A job point was gained at 30,001 CP instead of 30,000.
- Abyssea time counted down in whole-minute steps that lost the remainder each time, and could go
  below zero. It keeps the seconds and stops at 0.
- Loading in Abyssea used the default string instead of the Abyssea one; loading in Dynamis now
  assumes a 60-minute limit (flagged in the window) instead of showing no timer.
- The Dynamis granules reset when you change zones, so a new run doesn't start with the last run's.

## Original values (text mode strings)

`xp.current`, `xp.tnl`, `xp.rate`, `xp.total`, `xp.job`, `xp.job_abbr`, `xp.job_level`,
`xp.sub_job`, `xp.sub_job_abbr`, `xp.sub_job_level`, `lp.current`, `lp.tnm`,
`lp.number_of_merits`, `lp.maximum_merits`, `cp.current`, `cp.rate`, `cp.total`, `cp.tnjp`,
`cp.number_of_job_points`, `ep.current`, `ep.rate`, `ep.tnml`, `ep.master_level`,
`sparks.current`, `sparks.maximum`, `accolades.current`, `accolades.maximum`, `dynamis.KIs`,
`dynamis.entry_time`, `dynamis.time_limit`, `dynamis.time_remaining`, `abyssea.amber`,
`abyssea.azure`, `abyssea.ruby`, `abyssea.pearlescent`, `abyssea.golden`, `abyssea.silvery`,
`abyssea.ebon`, `abyssea.time_remaining`.

## Files

| File | What |
| --- | --- |
| `attainment.lua` | Packets, counters, commands (Byrth's PointWatch, plus the switch between nui and text) |
| `ui_nui.lua` | The nui window: layout, drag, collapse, hiding |
| `layer.lua` | nui's command builder (from nui's `example/`, rounding made Lua-version-proof) |
| `statics.lua` | Defaults (now with the `nui` block), tables, `initialize()` |
| `message_ids.lua` | Abyssea message ids (unchanged) |
| `nexus_client.lua` | Nexus's client (an unchanged copy from Nexus 1.0) |
| `update_check.lua` | Says in chat when a newer version is on GitHub (1.26) |
| `libs/_attainment.dll` | The nui DLL, built from `plugin/` |
| `plugin/` | The DLL source and build scripts |

## Version history

- **1.26** - First release on GitHub (github.com/Valdimar/Attainment): update check on login; the DLL ships
  ready built.
- **1.25** - The minimized view is a game window again (frame and title), with its short coloured line and
  the `+` button inside.
- **1.24** - A `-` button, always shown, minimizes the window; a `+` button at the strip's right end opens it
  again. Clicking the top edge or the strip itself no longer does either.
- **1.23** - The strip's labels are `Me`, `JP` and `ML` (were `M`, `J`, `L`).
- **1.22** - Minimized is now a frameless strip with short labels and coloured numbers (`M 12.88  J 287.7
  L 20`, `27m  55 1 0 0 0 24 184`), replacing the one-line window. Click it to open.
- **1.21** - `//att layout side`: the Dynamis / Abyssea section in a column on the right, a line between it
  and the rows. `//att layout stack` (default) keeps it under the rows.
- **1.20** - The hover box has no "Progress" line for Merits and Job Points either: "Now" shows the points
  (`12.88 / 30`) and "Next merit" / "Next JP" what's left.
- **1.19** - Nexus support (`nexus_client.lua`): Nexus lists Attainment as running instead of "not
  reporting", and orders its window; Attainment's own reorder and title gap are off while Nexus is ordering.
- **1.18** - The hover box no longer repeats the same numbers as "Now" and "Progress" (EXP, ML); Progress
  stays for Merits and Job Points, where it's the LP / CP toward the next point.
- **1.17** - Fix: while docked, Attainment no longer calls GearLens every 10 s forever when GearLens isn't
  loaded, or during cutscenes (GearLens's hidden panel still answers): every 10 s for the first minute of
  silence, then once a minute.
- **1.16** - The time-to-next-point estimates (on the rows and in the hover box) and the merits/hr / JP/hr
  lines are removed, with `//att eta`; each row shows just its rate.
- **1.15** - Sharp text: the scale is snapped to whole screen pixels (`//att crisp`), and the layout is
  tighter (padding 10, gauges 5, lines 16, default width 220) so the window stays about the same size. A
  saved spot, and the old default width / spacing / top, are converted once.
- **1.14** - Fixes: logging in on another character now moves the window to that character's spot (and its
  size, docking and rows) without a reload; a mistake in a text-box string in `settings.xml` no longer raises
  an error on every zone change (in text mode chat says so once); entering Abyssea shows the 5 minutes you
  have to get Visitant Status as a countdown (`Get Visitant 4:32`) until the game gives your real time.
- **1.13** - The lights on the collapsed Abyssea line are always shown (`//att lights` removed).
- **1.12** - Collapsed in Abyssea, the line also shows your seven lights (in their colours); its hover box
  names them with their caps, and in Dynamis lists the time and granules.
- **1.11** - Docked, Attainment rejoins nui after GearLens so it's drawn on top (needs GearLens 1.8): no gap
  in GearLens's edge needed. `//att dock ontop`.
- **1.10** - Docked below GearLens, the frame title isn't covered by GearLens's edge (needs GearLens 1.4).
- **1.9** - Fix: job points were read for the old job right after a job change (or not at all, which
  stopped the window updating). `(sync)` on the ML row while level-synced. Rates read `35k / hr`; an old
  (dimmed) rate is shown without a time to the next point.
- **1.8** - The jobs moved into the frame's title, like GearLens; the header row is gone (about one
  row shorter). Click the top edge to collapse.
- **1.7** - Time to the next point on each row; hover box with each row's details (every row when
  collapsed). Fixes: Abyssea lights start at 0 on each visit (the game clears them when you leave);
  Dynamis - Divergence ([D]) zones are treated as normal zones (no granules, no 60-minute clock);
  the rates start over when you change main job; hiding while zoning now also catches the zone-out
  request and your character vanishing, and comes back 3 s after you're in the new zone; a rate with
  no gains for 2 minutes is dimmed.
- **1.6** - GearLens's hover box shows over Attainment (needs GearLens 1.3).
- **1.5** - Docking to GearLens (needs GearLens 1.2): snap by dragging, `//att dock`.
- **1.4** - `//att roe show` / `hide` for the Sparks and Accolades line.
- **1.3** - `//att size` (default 85%) scales the whole window; default width 260 (was 300).
  A saved position and a width of 300 are converted once, so the window stays where it was.
- **1.2** - Less space above the job line (was 30, now 18; `//att top` to adjust). Capped Merits
  and Job Points show as `30.00 / 30` and `500.00 / 500` instead of counting past the cap.
- **1.1** - `//att lock` / `unlock`: lock the window in place.
- **1.0** - Renamed Attainment (`//att`), nui window (Valdimar), settings imported from PointWatch. Fixes above.
- 0.240420 and earlier - Byrth's PointWatch (see the original ReadMe).

## Credits

- PointWatch by Byrth (BSD 3-Clause).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `plugin/NUI-LICENSE`).
  The art is read from your own game install; none of it ships with the addon.
