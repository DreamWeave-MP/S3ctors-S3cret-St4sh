# H3UI parity, phase 2: the scrolling reference windows

Five more of the 61 vanilla layouts have an H3UI reconstruction, twelve in all: the inventory, the
stats window, the spell window, a container and a dialogue. They are the windows that scroll, and
each is built from the phase 2 primitives: H3UI's window, scroll container, item slot and meter.

The numbers come from one capture run of [`capture.lua`](../../../../scripts/h3/parity/capture.lua)
and the differ beside this folder. The run was unattended: the game ran headless at 1920x1080 and a
script pressed the keys and buttons the run asks a player for. Nobody has yet made the run by hand
in a visible game.

- Engine: openmw-forge das-uberbranch, Lua API revision 167; layouts and skins from
  <https://gitlab.com/OursCodeur/openmw> at `c5e5a9a6362c35512823884753d2d5284af204fa`.
- Content: Morrowind, Tribunal, Bloodmoon, `H3lp Yours3lf.esp`, the two parity scripts.
- Start: the Census and Excise Office in Seyda Neen, five Ash Yams in the inventory, a new
  Dark Elf acrobat wearing no armour.
- Window places and sizes: the defaults of `[Windows]` in `settings-default.cfg`.
- [`report.md`](report.md) is the differ's own output for the run, all 61 rows.

## The five windows

Vanilla first, H3UI second. A pixel differs when it is not identical: there is no tolerance, so a
frame drawn from a different texture differs along its whole length.

| Layout | Window | Compared | Differing | Share |
| --- | --- | ---: | ---: | ---: |
| inventory_window | 864x410 | 315020 | 50387 | 16.0% |
| stats_window | 820x486 | 398520 | 62082 | 15.6% |
| spell_window | 691x550 | 380050 | 43205 | 11.4% |
| container_window | 748x410 | 306680 | 39549 | 12.9% |
| dialogue_window | 1344x486 | 179424 | 65829 | 36.7% |

The dialogue's share is of what is left once its history is masked, which is most of the window.

![inventory_window](inventory_window-pair.png)
![stats_window](stats_window-pair.png)
![spell_window](spell_window-pair.png)
![container_window](container_window-pair.png)
![dialogue_window](dialogue_window-pair.png)

Every window is the size and in the place of its vanilla counterpart, and so is every pane, box,
list and button inside it. The lines of the three lists match pixel for pixel: the attributes and
skills of the stats window with their values, the spell window's power, and the dialogue's
services. So do the item icons. The difference images, [inventory](inventory_window.png),
[stats](stats_window.png), [spells](spell_window.png), [container](container_window.png) and
[dialogue](dialogue_window.png), show what is left.

## What still differs, and why

1. **Window frame and caption.** The largest region of every window: 34804 pixels of the
   inventory, 35596 of the stats window, 32040 of the spell window, 31432 of the container and
   52740 of the dialogue. H3UI draws Morrowind chrome from its own atlas, not from the game's
   border textures, so the frame matches in colour and not pixel for pixel, as in
   [phase 1](../phase-1/README.md). The caption's text is not in the same place either.
2. **Thin frames.** Every `MW_Box` outline differs for the same reason: the boxes of the stats
   window, the avatar's, both item views, the spell list, the effect strip, the dialogue's
   history and its topic list.
3. **Text in the header colour is one step darker in vanilla.** The engine draws
   `fontcolour=header` as 223, 200, 158 where Lua's `rgb(223, 201, 159)` draws as written. It
   marks the stats window's labels and group titles and the spell window's "Powers". Text in the
   normal colour is identical.
4. **Bars are flat.** The three bars of the stats window (6935 pixels), the encumbrance bar and
   the disposition bar are an H3UI meter, which fills with one colour; vanilla fills with a
   shaded texture. The bars' frames and numbers are in the same place.
5. **The scroll bar.** 6064 pixels of the stats window. H3UI's scroll bar is its own design: no
   arrow buttons, a different thumb.
6. **Rules between groups** are a flat line two pixels thick; `MW_HLine` is a texture.
7. **Item slots.** An H3UI item slot draws a frame around every item, and the worn ones in the
   active colour; vanilla draws a backdrop behind worn items only, and a shadow under every icon.
   A stack's count sits two to three pixels nearer the corner. The icons are in the same place.
8. **Buttons and edit boxes** differ as phase 1 found: frame grain, and a label one pixel low.
   The inventory's selected category is drawn in the active colour without vanilla's pressed
   frame.
9. **The avatar's legs.** 3416 pixels of the inventory. The differ places the `Avatar` mask by
   the layout's own geometry, and `InventoryWindow::adjustPanes` resizes that pane in C++, so the
   mask covers the top of the figure only. The reconstruction leaves the avatar's box empty.
10. **The dialogue's first line.** "What do you want?" is inside the masked history; the
    reconstruction leaves the history empty.

## What Lua is not told

The reconstructions show the game's state through the Lua API, and three things are not in it at
this engine commit:

- **Armour rating.** The inventory computes it for a body with no armour on it, as
  `NPC::getArmorRating` does, and is wrong for any other. The manifest's state says so.
- **The chance of casting a spell.** A spell's line shows its cost alone, where the engine shows
  cost and chance. The fixture's player knows no spells, so no capture shows it.
- **The topics the player may raise.** The dialogue lists the actor's services and the rule under
  them; the topics that follow in the game are missing. The clerk of the fixture has none yet.

A container whose contents are leveled is a fourth: the engine resolves it for its own window
only while the window is open, and anew each time. The fixture uses a basket of fixed contents.

## What changed for the earlier layouts

- A text box that names no alignment now takes its skin's, and text of the `NormalText` and
  `SandBrightText` skins takes the header colour. Both were found through the stats window.
- The seven phase 1 layouts were captured in the same run. Their counts are those of the phase 1
  report, but for wait_dialog, at 11311 where it was 11313.

## Capturing a window about an object

The container and the dialogue have a new way to open, `target`: the fixture finds the nearest
container or actor of the record the manifest names and opens the mode on it, where phase 1 had to
ask for a click. The engine shows the inventory beside a container, so the fixture captures the
baseline and the reconstruction with the inventory up, and only the container's window differs.
