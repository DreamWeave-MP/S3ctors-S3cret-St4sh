# H3UI parity, phase 1: first report

Seven of the 61 vanilla layouts have an H3UI reconstruction. This report says how far each is from
the window it stands for, what was fixed to get there, and what the other 54 wait on.

The numbers come from one capture run of [`capture.lua`](../../../../scripts/h3/parity/capture.lua)
and the differ beside this folder. The run was unattended: the game ran headless at 1920x1080 and a
script pressed the keys and buttons the run asks a player for. Nobody has yet made the run by hand
in a visible game.

- Engine: openmw-forge das-uberbranch, Lua API revision 167; layouts and skins from
  <https://gitlab.com/OursCodeur/openmw> at `c5e5a9a6362c35512823884753d2d5284af204fa`.
- Content: Morrowind, Tribunal, Bloodmoon, `H3lp Yours3lf.esp`, the two parity scripts.
- Start: the Census and Excise Office in Seyda Neen, five Ash Yams in the inventory.
- [`report.md`](report.md) is the differ's own output for the run, all 61 rows.

## The seven layouts

Vanilla on the left, H3UI on the right. "Before" is the same run at the commit before the fixes
below; "now" is this run. A pixel differs when it is not identical: there is no tolerance, so
a frame drawn from a different texture differs along its whole length.

| Layout | Window | Compared | Differing before | Differing now |
| --- | --- | ---: | ---: | ---: |
| text_input | 320x97 | 22040 | 4321 | 3981 |
| count_window | 320x128 | 38560 | 12966 | 11334 |
| wait_dialog | 380x146 | 55480 | 55480 | 11313 |
| confirmation_dialog | 154x76 | 11704 | 11704 | 4088 |
| messagebox | 320x36 | 11520 | 11520 | 3176 |
| interactive_messagebox | 387x78 | 30186 | 30178 | 6592 |
| infobox | 371x146 | 54166 | 54111 | 17813 |

![text_input](text_input-pair.png)
![count_window](count_window-pair.png)
![wait_dialog](wait_dialog-pair.png)
![confirmation_dialog](confirmation_dialog-pair.png)
![messagebox](messagebox-pair.png)
![interactive_messagebox](interactive_messagebox-pair.png)
![infobox](infobox-pair.png)

Every window is now the size and in the place of its vanilla counterpart, and every button, edit
box and line of text is where vanilla puts it to within a pixel. What still differs:

1. **Frame grain.** H3UI draws Morrowind chrome from its own atlas, not from the game's border
   textures, so a frame matches in colour and not pixel for pixel. It is the largest region of
   every layout but count_window, where the scroll bar is larger: 3272 pixels of text_input, 3520 of count_window, 4144 of wait_dialog, 1912 of
   confirmation_dialog, 1408 of messagebox, 3794 of interactive_messagebox and 4072 of infobox.
2. **Text in SandText is one pixel low.** The skin draws its text one pixel above its widget
   (`SandText`, basis offset `0 -1`); H3UI's text has no such offset. Moving H3UI's text up one
   pixel leaves no differing pixel in the date and the notice of wait_dialog or in either text of
   count_window. The label of text_input uses `ProgressText`, which has no offset, and matches
   as it is.
3. **A button's label is one pixel low.** `MW_Button` keeps three pixels above its text and five
   below; H3UI centres the label. A few pixels still differ after allowing for it.
4. **Centred text of an odd width is one pixel right.** The message of messagebox and of
   confirmation_dialog match exactly when moved one pixel left.
5. **The scroll bar.** H3UI has a slider that fills from the left and no scroll bar: 5364
   differing pixels of count_window and 1726 of wait_dialog, where the bar has no reconstruction
   at all because the slider needs a set width.
6. **The class choice buttons** are infobox's largest regions after its frame, at 3364, 3084 and
   3060 pixels: each is a button's frame and its label, both covered above.

## Fixed in this phase

- An auto-sized surface drew its frame the size of its content and let the padding push the
  content out of it. Three of the seven reconstructions drew as an empty strip or a clipped box.
- A button was 8 pixels narrower than vanilla's: `AutoSizedButton` asks for its text plus 24.
- Morrowind chrome was two thirds as bright as vanilla's borders. The thick frame now averages
  119, 99, 64 on screen against vanilla's 119, 99, 63.
- The reconstructions themselves followed the layout files but not the C++ that sizes these
  dialogs. Each now takes its margins from the engine code that sets them.

[`tests/h3ui_parity_theme.lua`](../../../../../../tests/h3ui_parity_theme.lua) holds the frame
thicknesses, the button skin's size, the button's padding and the text size to the skins in
`vanillaMetrics.lua`.

## What phase 2 has to supply

Counted over all 61 layouts: the widget types a layout uses that the reconstructions cannot yet
build, and what stands in for each in H3UI.

| Vanilla widget | Layouts | H3UI needs |
| --- | ---: | --- |
| ImageBox | 19 | nothing new: the image component, with each layout's texture |
| ScrollView | 16 | a scrolling container with a vanilla scroll bar |
| ItemView, ItemWidget, ItemChargeView | 11 | an item grid on the scrolling container; itemSlot exists |
| ListBox, MWList, ListWrapper | 10 | a list with selection and keyboard focus, on the scrolling container |
| ScrollBar | 8 | a scroll bar: arrows, a track and a thumb, at any width |
| ProgressBar, MWDynamicStat | 8 | nothing new for the bar: meter; the stat row is a recipe |
| TabControl, TabItem | 3 | nothing new: tabs, to be held to the tab skins |
| ComboBox | 3 | a drop-down: selector cycles and does not open a list |
| ImageButton | 3 | nothing new: iconButton |
| SpellView, SpellWidget | 3 | a spell list on the scrolling container |
| MWAttribute, MWSkill | 2 | a recipe: a name and a value in a row |
| BookPage | 2 | paged, typeset text; H3UI has only the book's frame |
| BackgroundImage, LuaAdapter | 2 | nothing: a full-screen image, and the engine's own slot for Lua pages |

Beyond widgets:

- **Skin text offsets.** Items 2 and 3 above need text and button to take a per-skin offset.
- **Focus.** The main menu and the confirmation dialog show a highlighted button by key focus.
- **Drag and drop** for every layout with items.

## What the engine does not let Lua do

- Place or size a vanilla window, so a window is found in the capture by comparing shots.
- Read the screenshots folder, or learn when a screenshot has been written. The engine writes one
  at a time and drops a request made meanwhile, so the run waits a second between shots.
- Measure text. Every size that follows a text's width is left to the engine's own layout.
- Close an interactive message box, the count window or a confirmation dialog, or hear that one
  opened or closed. The run asks for a click and watches the pause state or the mouse.
- Hide the HUD without hiding message boxes and tooltips with it, so the run draws its own
  prompts.

## The 54 layouts not started

9 need no new widget and wait only on a reconstruction and a way to open them:
`persuasion_dialog`, `edit_note`, `trainingwindow`, `chargen_class_description`, `chargen_select_specialization`, `mainmenu`, `interactive_messagebox_notransp`, `quickkeys_menu_assign`, `console`.

| Layout | Group | Opens from | Widgets it waits on |
| --- | --- | --- | --- |
| inventory_window | main | a UI mode | ImageBox, ItemView, MWDynamicStat |
| inventory_tabs | main | by hand | ImageBox |
| stats_window | main | a UI mode | ProgressBar, ScrollView |
| spell_window | main | a UI mode | SpellView |
| map_window | main | a UI mode | ImageBox, ScrollView |
| container_window | main | by hand | ItemView |
| companion_window | main | by hand | ItemView, MWDynamicStat |
| trade_window | main | by hand | ImageBox, ItemView |
| dialogue_window | dialogue | by hand | BookPage, MWList, ProgressBar, ScrollBar |
| journal | dialogue | a UI mode | BookPage, ImageBox, ImageButton, MWList |
| book | dialogue | by hand | ImageBox, ImageButton |
| scroll | dialogue | by hand | ImageBox, ImageButton, ScrollView |
| persuasion_dialog | dialogue | by hand | nothing new |
| edit_note | dialogue | by hand | nothing new |
| alchemy_window | services | a UI mode | ComboBox, ItemView, ItemWidget |
| enchanting_dialog | services | by hand | ItemWidget, MWList, ScrollView |
| spellcreation_dialog | services | by hand | MWList, ScrollView |
| edit_effect | services | by hand | ImageBox, ScrollBar |
| spell_buying_window | services | by hand | ScrollView |
| merchantrepair | services | by hand | ScrollView |
| repair | services | by hand | ItemChargeView, ItemWidget |
| recharge_dialog | services | by hand | ItemChargeView, ItemWidget |
| trainingwindow | services | by hand | nothing new |
| travel_window | services | by hand | ScrollView |
| itemselection_dialog | services | by hand | ItemView |
| magicselection_dialog | services | by hand | SpellView |
| chargen_race | chargen | a character creation dialog | ImageBox, ListBox, ScrollBar |
| chargen_class | chargen | a character creation dialog | ImageBox, ListBox, MWAttribute, MWSkill |
| chargen_class_description | chargen | by hand | nothing new |
| chargen_create_class | chargen | a character creation dialog | MWAttribute, MWSkill |
| chargen_generate_class_result | chargen | by hand | ImageBox |
| chargen_birth | chargen | a character creation dialog | ImageBox, ListBox, ScrollView |
| chargen_review | chargen | a character creation dialog | MWDynamicStat, ScrollView |
| chargen_select_attribute | chargen | by hand | ScrollView |
| chargen_select_skill | chargen | by hand | ScrollView |
| chargen_select_specialization | chargen | by hand | nothing new |
| levelup_dialog | chargen | a UI mode | ImageBox, ScrollView |
| mainmenu | system | a UI mode | nothing new |
| settings_window | system | by hand | ComboBox, ListBox, LuaAdapter, ScrollBar, ScrollView, TabControl, TabItem |
| savegame_dialog | system | by hand | ComboBox, ImageBox, ListBox |
| loading_screen | system | by hand | BackgroundImage, ScrollBar |
| wait_dialog_progressbar | system | by hand | ProgressBar |
| jail_screen | system | by hand | ScrollBar |
| interactive_messagebox_notransp | system | an interactive message | nothing new |
| hud | overlays | the HUD | ImageBox, ItemWidget, ProgressBar, ScrollView, SpellWidget |
| tooltips | overlays | by hand | ImageBox, ProgressBar |
| quickkeys_menu | overlays | a UI mode | ItemWidget |
| quickkeys_menu_assign | overlays | by hand | nothing new |
| controllerbuttons | overlays | by hand | ImageBox |
| screen_fader | overlays | by hand | ImageBox |
| screen_fader_hit | overlays | by hand | ImageBox |
| console | overlays | by hand | nothing new |
| debug_window | overlays | by hand | TabControl |
| postprocessor_hud | overlays | by hand | ListWrapper, ScrollView, TabControl |
