# H3UI parity tools

Tools for H3UI's vanilla parity harness (issue #11): they measure how far an H3UI window is from the
engine's own, in pixels. They are a [jess](https://DreamWeave-MP.github.io/jess) package written in
JSL, and run with jess 0.3.0, the version CI pins in `.github/workflows/h3ui_tests.yml`.

Run every command from this folder. `jess workspace sync --locked` fetches the packages `jess.lock`
pins into `.jess/`, which git ignores.

## extract

Writes `scripts/h3/parity/vanillaMetrics.lua` from an OpenMW checkout's `files/data/mygui`: every
skin in the 17 `.skin.xml` files and every layout in the 61 `.layout` files, as the XML declares
them.

```sh
jess workspace run extract --trusted -- <openmw checkout> ../../scripts/h3/parity/vanillaMetrics.lua \
  <repository URL> '<build>'
```

- **Commit:** the checkout's own `HEAD`, recorded at the top of the file and in `source.commit`.
- **Clean checkout required:** a checkout whose `files/data/mygui` has local changes is refused.
- **Values are declared, not resolved:**
  - attributes keep their XML names, including upstream's capitalised `Align`, which MyGUI ignores;
  - coordinates (`position`, `offset`, `size`, `position_real`) become lists of numbers;
  - properties and user strings stay in file order as `{ key, value }` pairs.
- **Alignment is the reader's job:** MyGUI resolves alignment and skin offsets against the parent's
  size at run time, so whoever reads the file applies that arithmetic.
- **Stable output:** the file is laid out the way Stylua lays it out, so `stylua --check` passes and
  extracting again from the same commit changes nothing.

Re-extract whenever the build that captures move to a new engine commit.

## The manifest

`scripts/h3/parity/manifest.lua` has one entry per reference layout, in #11's order. Each entry
gives:

- its group;
- how the capture fixture opens it (`opens`);
- the game state it needs;
- the widgets every diff masks;
- its status: `not started`, `fixture`, `diffed` or `exact`.

The file's header defines each field.

The manifest test holds it to the metrics module:

- every extracted layout is classified exactly once, so a layout added upstream fails the test
  until it has an entry;
- every mask names a widget of its layout;
- every mode and window is one Lua can open at the engine commit the metrics came from;
- only a dialog entry gives closing steps.

## Capturing in game

`examples/h3-parity.omwscripts` is the opt-in capture fixture, loaded like
`examples/h3-fixtures.omwscripts`. Load `examples/h3-parity-auto.omwscripts` after it, and a run
starts by itself two seconds into the game, over every layout the manifest has a fixture for. Or
start a run from the console:

```text
luap
I.H3UIParity.run()
I.H3UIParity.run { layouts = { 'messagebox', 'wait_dialog' }, settleSeconds = 0.5, shotSeconds = 1 }
```

Leave `notify on saved screenshot` off in `settings.cfg`, as it is by default: its message box
would be in the next capture.

The run waits for the console and every menu to close. It then:

1. **Checks the content list.** It refuses to run with anything loaded besides the three vanilla
   masters, `H3lp Yours3lf.esp`, the fixture's own files, and the `builtin.omwscripts` the engine
   always adds.
2. **Records the conditions** as `S3TRACE` lines: screen and Windows layer size, API revision,
   content list, `fMessageTimePerChar`, and its own timings.
3. **Freezes the scene:** it pauses the world and hides the HUD.
4. **Shows a status line** at the top of the screen: the layout it is on, and anything it needs
   from you. The line is taken down for every capture.
5. **Captures each layout** three ways, each twice:
   - **baseline:** the screen without the window;
   - **vanilla:** the engine's window;
   - **h3:** the H3UI reconstruction over the baseline, where one exists.

   It waits `settleSeconds` before a capture, writes a `capture`/`shot` trace line, calls
   `debug.takeScreenshot()`, and leaves the engine `shotSeconds` to write the file.
6. **Asks for what no Lua call can do,** and goes on when the game shows that it was done:
   - **a character creation dialog:** close it as the line says. The run goes on when the
     dialog's UI mode has gone.
   - **an interactive message:** click OK. The run goes on when the engine stops pausing the
     world for it.
   - **a window only a click opens** (`manual`): the fixture opens the menu, and captures on the
     click the line asks for. Then press Escape until the menu closes.

   A window about one object (`target`: a container's, a dialogue) needs nothing from you. The
   fixture opens it on the nearest container or actor of the record the manifest names, and
   fails the layout when none is in the loaded cells.

   Every request is also a `prompt`/`show` trace line that names its `step` and `layout`, for a
   script that drives the game.
7. **Goes on past a window that does not open.** The layout gets a `layout`/`fail` trace line
   with the reason. A dialog entry with no closing steps, or a manual entry with no menu to open
   it from, gets a `layout`/`skip` line.

A run that is stopped, or that fails, gives back the windows it hid, shows the HUD, runs the world
again and says why on screen. A dialog that is open at that moment keeps its mode, so it can still
be clicked through.

Engine limits it works around, all at the metrics' engine commit:

- **No Lua API places a vanilla window.** The engine decides where each window goes, so the
  differ finds each window from the baseline instead.
- **Lua cannot see the screenshots folder.** The fixture cannot wait for a file. The engine logs
  `<path> has been saved` for each screenshot, and the differ pairs those lines with the
  fixture's `shot` lines in `openmw.log`.
- **The engine writes one screenshot at a time,** and drops a request made while it is writing.
  That is what `shotSeconds` is for.
- **A message box shows only with the HUD,** and stays for its length times
  `fMessageTimePerChar`. So the `message` layout has the HUD in all three variants, and the
  fixture waits the box out, HUD hidden, before the reconstruction.
- **The engine reports nothing when an interactive message opens or closes,** and Lua cannot
  close one. It does pause the world. The fixture stops time instead of pausing while one is up,
  and watches the engine's own pause. The scene moves once when it does, so that layout's
  baseline is captured after the message has gone.
- **The engine reports nothing when a window opens from a menu,** such as the count window or
  the exit confirmation. The click that opens it is the only sign. A menu also lights the button
  under the cursor once it has been clicked, so the baseline is captured after the click, and
  the differ takes the largest change as the window.
- **A character creation dialog stays until it is clicked through.** Clearing its UI mode leaves
  it on screen, modal and out of reach, where it keeps every other menu shut; setting the mode
  again makes a second one (`apps/openmw/mwgui/charactercreation.cpp`). Clicking through one
  changes the character, and moves character creation on, so capture them in a new game.
- **A mode set with an empty window list is not the mode without its window.** Rest mode draws an
  empty frame that way. The baseline is the screen with no mode at all.
- **Lua cannot tell whether a UI replacer is loaded from a data folder.** Only the content list is
  checked; the rest is a capture condition you set by hand.

## Reconstructions

`scripts/h3/parity/reconstructions.lua` rebuilds seven layouts with H3UI components:
`messagebox`, `interactive_messagebox`, `confirmation_dialog`, `count_window`, `text_input`,
`wait_dialog` and `infobox`.

**From the metrics:** the declared sizes, positions, alignments, paddings, spacings, captions,
layers and skins (frame and opacity). Each MyGUI align flag becomes OpenMW's relativeSize,
relativePosition and anchor, so the engine keeps each child aligned.

**From the engine's C++,** cited in the module: what it sets at run time, such as texts, the
message box's 48-pixel bottom margin, and the interactive message box's paddings.

**What they cannot match, by design of this phase:**

- **Measured text:** the engine sizes several of these windows from measured text, and Lua cannot
  measure text. H3UI's auto sizing stands in for it.
- **Box-stretched scroll bars:** H3UI's slider needs a fixed track width, so a scroll bar that a
  box stretches (`wait_dialog`'s `HourSlider`) is left as empty space.

The diff measures both.

## diff

The first run's results are in [reports/phase-1](reports/phase-1/README.md), and the scrolling
windows' in [reports/phase-2](reports/phase-2/README.md).

Compares a capture run. It writes `report.md` and one `<layout>.png` difference image per compared
layout:

```sh
jess workspace run diff --trusted -- <openmw.log> <screenshots folder> <output folder>
```

- **Pairing:** each `capture`/`shot` line in the log takes the next screenshot the engine reports,
  as saved or failed. Screenshots are found by file name in the folder given.
- **Per layout, in manifest order:**
  - **not captured:** a capture is missing, or failed to save. The reason is given.
  - **unstable:** the two captures of a variant differ outside the manifest's masks, so the
    window had not settled.
  - **no window:** the vanilla capture matches its baseline.
  - **vanilla only:** there is no H3UI capture. The window is still recorded.
  - **diffed:** the comparison ran:
    - the window is where vanilla differs from its baseline. For a layout that opens from a
      menu (`inMode`), it is the largest 4-connected change: the menu draws its buttons
      differently once the window has its focus;
    - the compared rectangle also covers wherever the H3UI capture differs from the baseline;
    - the manifest's masks are placed inside the window by the layout's own geometry, as MyGUI
      aligns it;
    - every differing pixel counts, with no tolerance;
    - the report gives the count and the largest 4-connected differing regions.
- **Difference image:** differing pixels red, masked pixels grey, everything else the vanilla
  capture at a quarter of its brightness.
- **Sizes:** captures of different sizes are an error, never a count.

## Tests

```sh
jess workspace sync --locked
jess package check . --package-path .jess/packages
jess package test . --package-path .jess/packages
```

- **Golden tests:** two skins and one layout, with the expected tables written by hand from the
  XML.
- **XML reader:** the edge cases the real files contain.
- **Writer:** its layout, and a round trip through it.
- **Checked-in metrics:** the file is exactly what the extractor writes for it.
- **Manifest:** the checks above, and each mistake they exist to catch.
- **Differ:**
  - identical captures count zero, a one-pixel change counts one, a change inside a mask counts
    zero, and captures of different sizes are an error;
  - a window opened from a menu is its largest change;
  - log pairing, every layout outcome, and the regions and difference image;
  - the alignment arithmetic, held to `count_window`'s XML by hand;
  - one run end to end.
- **Style:** every file passes `@jess/style`.

CI runs both commands in the `Parity tools` job.
