---
title: S3maphore
description: Modern music management for OpenMW, inspired by MUSE and Dynamic Music.
date: 2025-06-06

taxonomies:
  tags:
    - Music
    - OpenMW-Lua
    - Frameworks

extra:
  icon: /img/S3maphoreIcon.webp
  cover: /img/S3maphoreBanner.webp
---

Your music, just the way you want it. No compromises, no bullshit, with a focus on scalability and extreme attention to performance optimization.

<!-- more -->

## Requirements

{{ requires(name="H3lp Yours3lf", url="@/h3lp_yours3lf/index.md", icon="/img/h3/icon.webp", note="OpenMW helper modules") }}
{{ requires_openmw() }}

## Introduction

{{ h3_usage(mod="S3maphore") }}

In order to understand how S3maphore works, you need to understand three basic ideas:

1. __Playlist__ - Just like in real life, S3maphore playlists are contextual. You may have a Spotify playlist for working out, long drives, or having a bad day - S3maphore playlists can run indoors, outdoors, in hostile areas, in bad weather, or even if you're using a specific type of magic.
2. __Priority__ - If two playlists should play at the same time, priority decides which one wins. Battle playlists don't have special powers - it's just a combat check in the rule and a really high priority value, so they win when you're actually fighting.
3. __Playdeck__ - S3maphore loads every playlist it can find in your OpenMW install and orders them by priority - like a big deck of cards. When conditions change, it deals the topmost playlist whose conditions are met.

Playlists are the atom, priority resolves conflicts, and the deck puts both into practice.

That's all you need to understand the mod. If you use a mod manager, installation is just as straightforward as any other OpenMW mod.

## Backstory

During OpenMW 0.49's development, music playback was dehardcoded and the groundwork for an incredibly powerful system was laid in OpenMW.

However, the public API was removed before release, and nothing has ever replaced it.

Music and programming are my two biggest passions in life. The solution seemed obvious - so S3maphore was made to fix that.

Why call it S3maphore?

In computing, a semaphore is a synchronization primitive designed to allow concurrent access to systems which may really only have one consumer at a time.

This definition and application both date back to mid-nineteenth century, when the semaphore was first developed as a safety measure for signalling train drivers on railways.

This one is no different - S3maphore is a full replacement for OpenMW's builtin music handling that can be configured or permutated in any way you can imagine.

Should you imagine one which it does not address, please let me know so we can improve it together.

## Installation

### Quick Install

S3maphore is one download. Everything it needs is in one folder, `00 Core`, with playlists for more than twenty music mods.

1. Install [H3lp Yours3lf](https://www.nexusmods.com/morrowind/mods/56417) 0.9 or newer first.
2. Download and install S3maphore with your OpenMW mod manager.
3. Keep `00 Core` enabled and enable `S3maphore.esp` in your content list.
4. Start the game. S3maphore works with Morrowind's normal `Explore` and `Battle` music immediately.

Two more folders are optional, because they have music in them:

- `01 Starwind` is for Starwind. Do not install it for Morrowind.
- `02 Songbook of the North` adds music for the towns, wilds and battles of Skyrim.

That is all there is to install. To use a supported music mod, install the music mod the way its own page says, and S3maphore finds its music by itself.

### Add-ons

Press `F6` in game and choose **Add-ons** to see every set of playlists S3maphore comes with: what it plays, which mod its music comes from, whether that music is installed, and a switch for it.

The sets most people want are on from the start. Sets that play in the same places as those are off, and S3maphore tells you once when you have music for one of them. A set without its music does nothing, whether it is on or off. The switches are kept in your save.

### Manual Installation

Do not copy the contents of the archive into Morrowind's `Data Files` folder. Extract the archive to a folder of its own, then add `00 Core` as a data directory in `openmw.cfg`.

The config generator below creates the entries. It includes both optional folders; remove their `data=` lines unless you want them.

{{ install_instructions() }}

### Updating From an Older Version

Before 1.0, every set of playlists had a numbered folder of its own. They are all in `00 Core` now. If you installed S3maphore by hand, delete every S3maphore line from `openmw.cfg` except these, with your own path in front:

```
data="/path/to/s3maphore/00 Core"
content=S3maphore.esp
```

If you used `07 Starwind Playlists` or `06 Songbook of the North`, add the folder that replaces it:

```
data="/path/to/s3maphore/01 Starwind"
data="/path/to/s3maphore/02 Songbook of the North"
```

If you put music of your own into S3maphore's folders, move it before you delete the old version. See below for a better place.

### Your Own Music

Keep your own music in a folder of your own, not in S3maphore's: an update then never touches it. Make a folder anywhere, put a `Music` folder in it, and add it to `openmw.cfg` after S3maphore:

```
data="/path/to/my music"
```

A song in `Music/ms/cell/dwemer` in there plays in Dwemer ruins, just as if it were in S3maphore's own folder. Playlist files of your own go in a `Playlists` folder beside `Music`.

You can also press `F6` and make a playlist from any songs you have, without touching a file.

### Compatibility With Other Music Mods

Dynamic Music and MUSE soundbanks are not natively supported. I have done my best to port every MUSE module and Dynamic Music soundbank I could, but, 100% coverage cannot be guaranteed by me alone. Your bug reports are so valuable!

Any mods which simply add to or replace music Morrowind already provides (EG, in the `Battle`, `Explore`, or `Special` folders) are natively compatible with zero extra work.

For example - Tamriel Rebuilt inclues an optional TRMusic addon. It adds new songs to both `Music/Explore` and `Music/Battle`. You install it the same way you always did. Nothing to see here.

Compatibility with Dynamic Music mods is provided on a case-by-case basis as they tend to be more specialized.

Some mods use MWScript to play music - I'm not bothering to document those as their compatibility surface is unchanged by this mod.

### Playlists and Music

Most sets hold playlists and no music. The music comes from another mod, or from you. `01 Starwind` and `02 Songbook of the North` have some of their own.

Every `.lua` file in a `Playlists` folder holds one or more playlists. S3maphore comes with an empty folder for most of them, where you can see which name it looks for. The vanilla `Explore` and `Battle` playlists work exactly like they always did: drop a new `.mp3` into `Music\Explore` or `Music\Battle`, and the game picks it up. S3maphore extends this to every playlist that chooses to do so.

A playlist without any songs is ignored. A playlist file with a mistake in it is skipped, everything else plays, and the **Add-ons** page explains what is wrong with it.

### The Sets

Each entry below tells you which mod a set's music comes from and which folders its playlists read.

#### Always There

The built-in `Explore` and `Battle` playlists, which are yours to change, switch off or replace.

Natively compatible with any mod that adds music to those folders.

- **Playlists:**
  - Explore: `Music\Explore`
  - Battle: `Music\Battle`
- **Compatible with:**
  - [0 A.D Music For Morrowind](https://www.nexusmods.com/morrowind/mods/45113)
  - [AMAR - Swordsman - A Music and Ambience Replacer](https://www.nexusmods.com/morrowind/mods/57456) NOTE: This one includes a large number of silence tracks which I recommend deleting.
  - [Battle for Wesnoth Music for Morrowind](https://www.nexusmods.com/morrowind/mods/45540)
  - [Luigi's More Music for Morrowind](https://www.nexusmods.com/morrowind/mods/53432)
  - [Morrowind Music Overdose](https://www.nexusmods.com/morrowind/mods/44084)
  - [Morrowind Music Overdose II](https://www.nexusmods.com/morrowind/mods/44083)
  - [Morrowind Music Overdose III](https://www.nexusmods.com/morrowind/mods/43410)
  - [Morrowind Music Overdose IV](https://www.nexusmods.com/morrowind/mods/43407)
  - [Stronghold Music](https://www.nexusmods.com/morrowind/mods/50326)
  - [Tamriel Rebuilt - TRMusic Addon](https://www.nexusmods.com/morrowind/mods/42145)
  - [Vindsvept Fantasy Music Overhaul](https://www.nexusmods.com/morrowind/mods/45089) WARNING: This one is actually not recommended in favor of the Vindsvept Solstheim set, but it still works
  - [Witcher 3 Music Overhaul](https://www.nexusmods.com/morrowind/mods/52562)
  - [Witcher Music](https://www.nexusmods.com/morrowind/mods/45369)
  - **Starwind-only:**
    - [Alternate Cantina Music For Starwind](https://www.nexusmods.com/morrowind/mods/52171)
    - [Alternate music for Starwind](https://www.nexusmods.com/morrowind/mods/52090)
    - [Starwind - KOTOR Music](https://www.nexusmods.com/morrowind/mods/53453)
    - [Starwind Music Replacer - Star Wars Conquest Mount and Blade soundtrack](https://www.nexusmods.com/morrowind/mods/52370)

#### On From the Start

- **Tamriel Rebuilt**
  - **Requires:** [Tamriel Rebuilt - Original Soundtrack](https://www.nexusmods.com/morrowind/mods/47254)
  - **Playlists:** folder-derived — each reads from `Music\<playlist id>\`, with two shared fallback dirs `Music\ms\general\trairdepths` and `Music\ms\general\tr dungeon`
    - ms/region/aanthirin
    - ms/region/armun ashlands region
    - ms/region/grey meadows region
    - ms/region/lan orethan
    - ms/region/mournhold hills
    - ms/region/seas
    - ms/region/telvannis
    - ms/region/velothis upper
    - ms/region/sacred lands region
    - ms/region/telvanni isles
    - ms/cell/imperialcity
    - ms/cell/mourncity
    - ms/cell/telcity
    - ms/interior/tr dwemer
    - ms/interior/tr cave
    - ms/interior/tr tomb
    - ms/region/alt orethan region _(disabled — serves as the Lan Orethan fallback target)_
    - sacred lands region fallback _(cascade-only — no tracks of its own)_
    - Tamriel Rebuilt - Thirr _(track-listed — reads `thirr*.mp3` from `Music\ms\region\aanthirin`)_

- **Project Cyrodiil**
  - **Requires:** [Project Cyrodiil Music - Anvil and Sutch](https://www.nexusmods.com/morrowind/mods/55779)
  - **Playlists:** folder-derived — each reads from `Music\<playlist id>\`
    - ms/interior/cyrodiil tombs imperial — Abecean Shores: Imperial Crypts
    - ms/interior/cyrodiil tombs colovian — Abecean Shores: Colovian Barrows
    - ms/interior/cyrodiil caves — Abecean Shores: Caves
    - ms/interior/cyrodiil ayleid — Abecean Shores: Ayleid
    - ms/cell/cyrodiil sutch — Abecean Shores: Kingdom of Sutch
    - ms/cell/cyrodiil anvil — Abecean Shores: Kingdom of Anvil
    - ms/cell/nine divine temples — Abecean Shores: Divine Temples
    - ms/region/cyrodiil brennan bluffs — Abecean Shores: Brennan Bluffs
    - ms/region/cyrodiil strident coast — Abecean Shores: Strident Coast
    - ms/region/cyrodiil stirk isle — Abecean Shores: Stirk Isle

#### MUSE Expansions

These are S3maphore playlist definitions for Scipio219's MUSE expansions. They do not include the music itself. Install the original expansion from Nexus, and S3maphore finds it. Every path below is relative to the `Music` folder in your OpenMW data directory.

- **Ashlander** — [Nexus](https://www.nexusmods.com/morrowind/mods/51255)
  - `Muse Ashlanders.lua`
    - `Music/ms/cell/ashlander`
    - `Music/ms/combat/ashlander`
  - `Muse Cavern of the Incarnate.lua`
    - `Music/ms/cell/incarnate`
- **Dwemer** — [Nexus](https://www.nexusmods.com/morrowind/mods/51169)
  - `Muse Dwemer.lua`
    - `Music/ms/cell/dwemer`
    - `Music/ms/combat/dwemer`
- **Sixth House** — [Nexus](https://www.nexusmods.com/morrowind/mods/51082)
  - `Muse Sixth House.lua`
    - `Music/ms/cell/6thhouse`
    - `Music/ms/combat/dagoth`
    - `Music/ms/combat/dagoth ur`
- **Tomb** — [Nexus](https://www.nexusmods.com/morrowind/mods/51407)
  - `Muse Tombs.lua`
    - `Music/ms/cell/tomb`
    - `Music/ms/combat/tomb`
- **Daedric** — [Nexus](https://www.nexusmods.com/morrowind/mods/51993)
  - `Muse Daedric.lua`
    - `Music/ms/cell/daedric`
    - `Music/ms/combat/daedric`
- **Empire** — [Nexus](https://www.nexusmods.com/morrowind/mods/52814)
  - `Muse Empire.lua`
    - `Music/ms/cell/empire`
    - `Music/ms/cell/imperial`
    - `Music/ms/combat/empire`
- **Hlaalu** — [Nexus](https://www.nexusmods.com/morrowind/mods/54639)
  - `Muse Hlaalu.lua`
    - `Music/ms/cell/hlaalu`
    - `Music/ms/combat/hlaalu`
- **Redoran** — [Nexus](https://www.nexusmods.com/morrowind/mods/55082)
  - `Muse Redoran.lua`
    - `Music/ms/cell/redoran`
    - `Music/ms/combat/redoran`
- **Telvanni** — [Nexus](https://www.nexusmods.com/morrowind/mods/55730)
  - `Muse Telvanni.lua`
    - `Music/ms/cell/telvanni`
    - `Music/ms/combat/telvanni`
- **Temple** — [Nexus](https://www.nexusmods.com/morrowind/mods/57875)
  - `Muse Temple.lua`
    - `Music/ms/cell/temple`
    - `Music/ms/combat/temple`
  - `Muse Almalexia.lua`
    - `Music/ms/cell/almalexia`
    - `Music/ms/combat/almalexia`
  - `Muse Vivec.lua` — broad Vivec coverage; excludes the palace track below
    - `Music/ms/cell/vivec`
  - `Muse Vivec Palace.lua`
    - `Music/ms/cell/vivec/vivecpalace.mp3`
    - `Music/ms/combat/vivec`

The following playlist files are also included for MUSE-compatible content. They are not separate Scipio219 expansion downloads.

- `Muse Mournhold.lua`
  - `Music/ms/cell/mournhold`
- `Muse Mournhold and Solstheim.lua`
  - `Music/ms/cell/solstheim pack`
- `Muse Regions.lua`
  - `Music/ms/region/ashlands pack`
  - `Music/ms/region/ascadian isles region`
  - `Music/ms/region/azura's coast region`
  - `Music/ms/region/bitter coast region`
  - `Music/ms/region/grazelands region`
  - `Music/ms/region/red mountain region`
  - `Music/ms/region/sheogorad region`
  - `Music/ms/region/west gash region`
- `Muse Caves.lua`
  - `Music/ms/interior/cave`
- `Muse Vampire.lua`
  - `Music/ms/combat/vampire`

#### Morrow Winds

[Morrow Winds](https://www.nexusmods.com/morrowind/mods/51734) is a separate music pack. These playlists use its music:

- `Muse Hlaalu.lua` — `Music/MS/cell/Hlaalu`
- `Muse Empire.lua` — `Music/MS/cell/Imperial`
- `Muse Mournhold.lua` — `Music/MS/cell/Mournhold`
- `Muse Mournhold and Solstheim.lua` — Solstheim
- `Muse Redoran.lua` — `Music/MS/cell/Redoran`
- `Muse Telvanni.lua` — `Music/MS/cell/Telvanni`
- `Muse Vivec.lua` — `Music/MS/cell/Vivec`
- `Muse Regions.lua` — the Ashlands, Ascadian Isles, Azura's Coast, Bitter Coast, Grazelands, Red Mountain, Sheogorad, and West Gash region folders
- `Muse Caves.lua` — Cave interiors
- `Muse Daedric.lua` — Daedric interiors
- `Muse Dwemer.lua` — Dwemer interiors
- `Muse Tombs.lua` — Tomb interiors
- `Muse Sixth House.lua` — `Music/MS/combat/Dagoth Ur`

#### CaptainCreepy Music Pack

[CaptainCreepy Music Pack](https://www.nexusmods.com/morrowind/mods/51769) is also a separate music pack. Its `00 CORE` option matches these S3maphore playlists:

- `Muse Hlaalu.lua` — `Music/MS/cell/Hlaalu`
- `Muse Empire.lua` — `Music/MS/cell/Imperial`
- `Muse Redoran.lua` — `Music/MS/cell/Redoran`
- `Muse Telvanni.lua` — `Music/MS/cell/Telvanni`
- `Muse Vivec.lua` — `Music/MS/cell/Vivec`
- `Muse Regions.lua` — the Ashlands, Ascadian Isles, Azura's Coast, Red Mountain, Sheogorad, and West Gash region folders
- `Muse Mournhold and Solstheim.lua` — Solstheim
- `Muse Daedric.lua` — Daedric interiors
- `Muse Vampire.lua` — `Music/MS/combat/Vampire`

The optional `01 TAVERNS` folder is supported by the Inns and Taverns set. The optional `02 VAMPIRE COMBAT` folder is supported by `Muse Vampire.lua`.

#### Off Until You Switch Them On

These play in places that another set already covers, so they are off until you switch them on under **Add-ons**.

- **Better Music System Redone** — [Nexus](https://www.nexusmods.com/morrowind/mods/46312)
- **Daggerfall Guild Themes** — [Nexus](https://www.nexusmods.com/morrowind/mods/53569)
- **General Dungeon** — your own music, in `Music/s3/dungeon` and `Music/s3/dungeon-combat`
- **Inns and Taverns** — [Nexus](https://www.nexusmods.com/morrowind/mods/55294)
- **Nordic Lands** — [Nexus](https://www.nexusmods.com/morrowind/mods/46222)
- **Provincial Music** — [Nexus](https://www.nexusmods.com/morrowind/mods/46229)
- **Redguard** — [Nexus](https://www.nexusmods.com/morrowind/mods/56798)
- **Secrets of the Crystal City** — [Nexus](https://www.nexusmods.com/morrowind/mods/51932)
- **Vindsvept Solstheim** — [Nexus](https://www.nexusmods.com/morrowind/mods/53597)

#### In Folders of Their Own

- **`01 Starwind`** — playlists for [Starwind](https://www.nexusmods.com/morrowind/mods/48909), with six songs by Rickoff
- **`02 Songbook of the North`** — playlists and music from [Songbook of the North](https://www.nexusmods.com/morrowind/mods/46936)

## Usage

Press `F6` to open the playlists. There you can see and change what plays where, make playlists of your own, and switch whole sets on and off under **Add-ons**. [The Playlist Editor](@/s3maphore/docs/getting-started/playlist-editor.md) explains it all.

Press `F8` to skip the current song, and `F7` to go back to the one before. Hold Shift as well to switch all music on or off.

Both keys can be changed on S3maphore's settings page, where you can also pick a controller button for each. The same page has switches for the song name on screen and for debug messages.

S3maphore is in English and partly in Swedish. More translations are greatly welcomed!

### For Playlist Authors

The [S3maphore documentation](@/s3maphore/docs/_index.md) covers playlist creation, playlist rules, shared actor polling, events, metadata, settings, and the public interface.

### Settings

S3maphore's main settings group is a `Player` scoped storage section called `SettingsS3Music`. It contains the following keys and values:

1. `Enable Debug Messages` - `Checkbox` - Whether or not to use verbose logging. See `openmw.log` for more details. Every line with S3maphore log outputs will start with `[ S3MAPHORE ]:`

1. `Enable Music` - `Checkbox` - Whether or not S3maphore will play music *at all*. Disabling it stops S3maphore playback; re-enabling it resumes normal contextual resolution.

1. `Show Track Info` - `Checkbox` - Whether or not the current playlist and track names will be shown when S3maphore changes songs.

1. `Enable Combat Music` - `Checkbox` - If this is disabled, combat music will never play. Added by request.

1. `Finish Previous Track` - `Checkbox` - Enabled by default, this setting prevents playlist changes with the same interrupt mode from interrupting music playback.

1. `Allow Friendly Interior Playlist Override` - `Checkbox` - disabled by default, this setting allows overriding the finish previous track setting, when entering a friendly interior, such as a tavern.

1. `Allow Dungeon Playlist Override` - `Checkbox`  - enabled by default, overrides the finish previous track setting when entering a dungeon.

1. `Allow Overworld Playlist Override` - `Checkbox` - disabled by default, allows playlist changes while traversing exteriors to override one another. May be removed in a later version as this was the main reason `Finish Previous Track` was implemented in the first place.

1. `Default Fade Duration` - `Number` - Global fadeOut duration used between tracks if a playlist doesn't specify its own.

1. `Enable Silence Tracks` - `Checkbox` - Enabled by default, allows S3maphore to stop music playback for a specified amount of time between track changes in the same playlist.

1. `Global Silence Chance` - `Number` - Defaults to `0.15`, this is the global chance for silence tracks to play. If a playlist specifies this value itself, that is used instead.

1. `Explore Silence Min Duration` - `Number` - Minimum duration for playback to stop between tracks, during Explore playlists. Randomly selected between this and the maximum value.

1. `Explore Silence Max Duration` - `Number` - Maximum duration for playback to stop between tracks, during Explore playlists. Randomly selected between this and the minimum value.

1. `Battle Silence Min Duration` - `Number` - Minimum duration for playback to stop between tracks, during Battle playlists. Randomly selected between this and the maximum value.

1. `Battle Silence Max Duration` - `Number` - Maximum duration for playback to stop between tracks, during Battle playlists. Randomly selected between this and the minimum value.

Playlist activation is runtime state. `S3maphore.setPlaylistActive(id, state)` can enable or disable a registered playlist during the current session; registration restores the playlist's declared `active` value on the next load. S3maphore does not persist activation independently by playlist ID.

{% credits(default=true) %}
All code was written by Dave Corley under the GPL3 license. Please enjoy my mod, hack away as you please, and respect the freedoms of your fellow modders and players in the meantime.  
I pour my entire heart, soul, and talent into this community. If you appreciate my work, please, [please consider supporting me on Ko-Fi.](https://ko-fi.com/magicaldave)  
I would do this full-time if I could only afford to.  
Thanks for listening <3 
{% end %}

You see S3maphore and your brain fills in the vowel without thinking.
