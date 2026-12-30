# Attainment

The addon is a clone of Byrth's PointWatch and redrawn with [nui](https://github.com/jintawk/nui) so it
sits in a real game window: the frame in your chosen window style, the game's fonts, and HP/MP-style
gauges for each kind of point.

**Author:** Valdimar @ Phoenix, from PointWatch by Byrth  **Version:** 1.35
**Commands:** `//att`, `//attainment`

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
- **Light targets** (1.34): `//att lights amber 48-64`, `//att lights azure 0`, `//att lights pearl 230` (at
  least 230), or `//att lights preset` for all three at once (BG-Wiki's Attohwa setup for Empyrean
  footwear). A light on target turns green, one over its target red, and its gauge gets a tick at each end of
  the target. The minimized box shows a light over its target in red, and the hover box adds `aim 48-64`.
  `//att lights clear` removes them.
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
  In Abyssea each light in the hover box says what it does (Pearl: more chests, Ebon: boosts all lights,
  Gold: more EXP, Silver: more cruor, Azure / Ruby / Amber: better blue / red / gold chests), and hovering the
  full window's Abyssea section shows the same list (1.33).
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

**Reloads keep the session** (1.34): `//lua r attainment` (or an update) used to start everything over.
Now the session's totals, gains, best rates and the last 10 minutes of gains (so the rates carry on) are saved
when the addon unloads, and read back if it loads again within 10 minutes on the same character. In the same
Abyssea or Dynamis zone the lights, time left and granules come back too. `//att reset` still starts over.

**Drag** the window anywhere by holding the left mouse button on it; the spot is saved per
character. `//att lock` stops it from being dragged (the `-` / `+` buttons still work, and
clicks on the window still don't reach the game); `//att unlock` frees it again. The first time, it opens where your old text box was. Clicks on the window don't reach
the game. It hides while zoning and during cutscenes, and (1.35) while docked to GearLens when GearLens is hidden
(`//gl hide`, its zoning or cutscene hide), coming back with it, and follows the game's UI scale (twice as big
on a 4K screen with a 1920 UI), times `size` percent (85% by default).

**Sharp text (1.15):** the game's body font is a pixel bitmap drawn without smoothing, so it's only
sharp when every font pixel covers a whole number of screen pixels. At 85% of 2x (1.7x) some pixels
came out two wide and some one, which made the text look uneven. With `crisp` on (the default) the
scale is snapped to the nearest whole number, 2x on a 4K screen with a 1920 UI, and the layout is
tighter (less padding, slimmer gauges, 16-pixel lines) so the window is about the same size as before.
`//att crisp off` goes back to exactly your `size`.

Text is ASCII only (the game font nui uses has nothing else).

## Nexus

Attainment carries `nexus_client.lua` (1.19), so Nexus (`//nx`) can manage it: Nexus's panel
lists it with Show / Hide, Lock / Unlock, its pin, Reload and Unload, and Nexus decides which window nui
draws on top where Attainment overlaps another nui addon (the lower one, so its title shows; the one
under the mouse after a moment, so its hover box isn't hidden). Attainment tells Nexus where its window
and hover box are whenever they change.

Without Nexus loaded, Attainment sends it nothing.

## Install

1. **Download:** on the GitHub page, **Code > Download ZIP**, then unzip it.
2. **Rename the folder** inside the zip from `Attainment-main` to **`Attainment`**: Windower loads an
   addon by its folder name.
3. **Put it in** `Windower4/addons/`, so the addon file is at
   `Windower4/addons/Attainment/attainment.lua`.
4. **Load it** in game: `//lua load attainment`. To load it every time, add `lua load attainment`
   to `Windower4/scripts/init.txt`.

(With git: `git clone https://github.com/Valdimar/Attainment` inside `Windower4/addons/`.)

The drawing library, `libs/_attainment.dll`, comes ready-built: nothing to compile. If it's
missing or blocked, the addon still works, with the original text box instead of a game window, and
chat says so.

**Updating:** unload the addon (`//lua unload attainment`), copy the new files over the old ones
(keep your `data/` folder: it holds your settings), and load it again. The game locks a loaded DLL,
so unload first or the copy fails on `libs/_attainment.dll`.

**Moving from PointWatch:** Attainment is a separate addon. Unload PointWatch (`//lua unload
pointwatch`, and take it out of `init.txt`) so the two don't both run. The first time it loads,
Attainment copies `addons/pointwatch/data/settings.xml` (your text box spots and strings, per
character) into its own `data/` folder. PointWatch's files aren't changed.

## Building the DLL yourself (optional)

Not needed to use the addon. The DLL is built from `plugin/`: `AttainmentModule.cpp` plus
`plugin/nui/`, an unchanged copy of [nui](https://github.com/jintawk/nui) 1.2.10, compiled into
this addon's own DLL (no installer, nothing shared with other addons). To build it yourself:

1. Install MSYS2 from [msys2.org](https://www.msys2.org/) in its default folder, `C:\msys64`.
2. Open **MSYS2 MINGW32** from the Start menu and run `pacman -S mingw-w64-i686-gcc` (once).
3. Unload the addon (`//lua unload attainment`), then double-click `plugin/build.bat`. It ends
   with `built libs/_attainment.dll` (about 690 KB).

On Linux or WSL: `sudo apt install g++-mingw-w64-i686`, then `sh plugin/build.sh`.

Other nui addons can run at the same time: they share one hook and one copy of the game's art.

## Commands

| Command | Does |
| --- | --- |
| `show` / `hide` / `toggle` | Turn the window on or off |
| `min` | Minimize to the small window, or open it again (same as the `-` / `+` buttons) |
| `layout [stack\|side]` | Dynamis / Abyssea section under the rows (default), or in a column on the right with a line between; alone: switch |
| `hover [on\|off]` | The hover box with a row's details (or every row when collapsed) |
| `lights [<light> <n\|lo-hi\|0\|off>]` | Abyssea light targets: `n` at least n, `0` none, `lo-hi` between, `off` no target. `lights preset` sets 230 Pearl, 48-64 Amber, 0 Azure; `lights clear` removes them all; `lights` alone lists them |
| `roe [show\|hide]` | Show or hide the Sparks / Accolades line (`roe` alone flips it) |
| `section <name> [on\|off\|auto]` | Rows: `xp` (default `auto`: below 99 only), `merits`, `jp`, `ml`, `currency` (Sparks/Accolades), `zone` (the Dynamis/Abyssea part). `section` alone lists them |
| `size <50-200>` | Window size in percent: frame, text and gauges together (default 85) |
| `width <pixels>` | Window width (default 220; it grows when text needs it) |
| `spacing <16-24>` | Pixels per line (default 16) |
| `top <6-40>` | Space between the frame's top edge and the first row (default 16) |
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
`scale`, `hide_in_cutscene`, `locked`, `pos`, `sections` and `lights` (the light targets). A reload also
writes `data/session.lua` (see "Reloads keep the session" above). The old `strings` and `text_box_settings` are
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
| `session.lua` | Keeps the session's totals, rates and Abyssea / Dynamis state across a reload (1.34) |
| `update_check.lua` | Says in chat when a newer version is on GitHub (1.26) |
| `libs/_attainment.dll` | The nui DLL, built from `plugin/` |
| `plugin/` | The DLL source and build scripts |

## Credits

- PointWatch by Byrth (BSD 3-Clause).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `plugin/NUI-LICENSE`).
  The art is read from your own game install; none of it ships with the addon.
