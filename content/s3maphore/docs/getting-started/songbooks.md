+++
title = "Songbooks"
description = "Put a playlist inside your mod by writing it in a book. No code, and no extra file."
weight = 16

[extra]
api_docs = true
kind = "guide"
+++

A songbook is a book that nobody reads but S3maphore. You make it in OpenMW-CS, write in it which songs to play and when, and save your plugin. The playlist is part of the plugin from then on: whoever installs your mod hears it, sees it in the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md) and can change it there. The book never has to be placed in the world.

## Making one

1. Put your songs in a folder inside of `Music`, such as `Music/balmora`.
2. In OpenMW-CS, open **World > Objects** and find the book `s3m_songbook`. Right-click it and pick **Clone Record**. Give the copy an ID that starts with `s3m_songbook`, such as `s3m_songbook_balmora`.
3. Open the copy, and change the text in it.
4. Save, and start the game.

`s3m_songbook` comes with `S3maphore.esp`. If you would rather not have your mod need that file, make any new book instead, with an ID that starts with `s3m_songbook`, and paste the example below into it.

## A whole one

```text
Name: Balmora Nights
Importance: City
Shuffle: yes

Songs:
  - music/balmora/*
  - music/explore/morrowind title.mp3

When:
  Region: West Gash Region
  Time: 20 to 6
  In combat: no
  Not:
    Weather:
      - Rain
      - Thunderstorm
```

It plays every song in `Music/balmora`, and one from the game itself, in the West Gash, at night, while nobody is fighting, unless there is rain or a thunderstorm.

## How it is written

- Each line is a **key**, a colon and a value: `Name: Balmora Nights`.
- What belongs to a key goes on the lines below it, **with spaces in front**. Two are enough, as long as lines that belong together have the same number.
- A **list** has a dash on every line. A short one can go on one line with commas: `Weather: Rain, Thunderstorm`. Any one of a list will do.
- Capitals do not matter, and neither do a missing space or a plural: `In combat`, `in combat` and `InCombat` are the same.
- Names of places can have commas in them, so several places always need a list with dashes.
- A name that looks like something else can go in quotes: `"Not a Town"`.
- A line that starts with `#` is a note to yourself.

To put another playlist in the same book, start again with another `Name:` below the first.

## The playlist

`Name`, `Songs`, `Importance` and `When` have to be there. The rest can be left out.

| Key | What it says | Examples |
| --- | --- | --- |
| `Name` | What the playlist is called. No two can have the same name. | `Balmora Nights` |
| `Songs` | Songs, and folders with everything in them. `music/` in front can be left out. | `balmora/*`, `balmora/night.mp3` |
| `Importance` | Which playlist wins when several could play. See [below](#importance). | `City`, `City - 5`, `450` |
| `When` | When it plays. See [below](#when-it-plays). `always` is everywhere and at all times. | `always` |
| `Shuffle` | Whether the songs come in a random order. They do when this is left out. | `yes`, `no` |
| `Repeat` | Whether it starts over after the last song. | `yes`, `no` |
| `Play one song only` | Plays one song, and then nothing until a saved game is loaded. | `yes`, `no` |
| `Enabled` | `no` leaves it to the player to switch it on. | `yes`, `no` |
| `Fade out` | How many seconds a song takes to fade when it is cut short. | `2` |
| `Silence between songs` | How many seconds it stays quiet after a song. | `none`, `10 to 30` |
| `Silence how often` | The chance of that silence. | `50%` |
| `When another could play` | Whether other music can cut its song short. | `Give way`, `Finish the song first`, `Start at once` |
| `Borrow songs from` | Other playlists, or songs, that it plays now and then. | `Explore` |
| `Borrow how often` | The chance of a borrowed song. | `25%` |
| `Title` | What is shown instead of the name. | `Balmora at Night` |
| `Description`, `Artist`, `Composer`, `Album`, `Year`, `Genre`, `Source`, `License` | Credits, which the playlist window shows. | `Jeremy Soule` |

A song can have a title and credits of its own, on the lines below it. Those below a folder are for every song in it:

```text
Songs:
  - music/balmora/night.mp3
    Title: Night over the Odai
    Artist: Your Name
```

### Importance

When several playlists could play, the most important one does. These are from the most important to the least. A number works too, and a lower one wins; `City - 5` is a little ahead of the others for cities.

| Importance | Number | For |
| --- | --- | --- |
| `Special` | 50 | Special events. It plays whether there is a fight or not. |
| `Battle marker` | 150 | A fight at one marked place. |
| `Battle` | 190 | A fight. |
| `Battle in the game` | 200 | The battle music the game came with. |
| `Theme` | 230 | Whoever you are talking to. |
| `Marker` | 250 | One marked place. |
| `Time of day` | 300 | Hours, wherever you are. |
| `Merchant` | 350 | Shops. |
| `Class` | 375 | Somebody's class. |
| `Faction` | 400 | A faction. |
| `Place` | 500 | One place, by its whole name. |
| `Tileset` | 600 | A kind of building or cave. |
| `Place name` | 700 | Places with a part of their name in common. |
| `City` | 800 | Cities. |
| `Region` | 900 | Regions. |
| `Anywhere` | 1000 | Everywhere. |
| `Never` | | Never by itself. Other playlists can borrow from it. |

While you fight, only playlists for battles and special events play, and those for battles play at no other time. So music for a fight needs `Importance: Battle`, or a number from 51 to 200.

## When it plays

Everything under `When` has to be true. Three keys change that, and can go inside each other:

| Key | What it says |
| --- | --- |
| `Any of` | One of what is under it is enough. |
| `All of` | All of it has to be true. Use it inside of `Any of`. |
| `Not` | None of what is under it may be true. |

```text
When:
  Any of:
    Region: West Gash Region
    All of:
      Place contains: Balmora
      Time: night
  Not:
    In combat: yes
```

`not` also works in front of a value: `Weather: not Rain`.

These are all the conditions. Each can be written as the first name or as the second, which is what [playlist files](@/s3maphore/docs/playlist-authoring/when.md) call it.

| Key | Also | Examples | True when |
| --- | --- | --- | --- |
| `Place contains` | `cellNameMatch` | `Balmora` | The name of the place has this in it. `But not` below it lists what it may not have. |
| `Place` | `cellNameExact` | `Balmora, Guild of Mages` | This is the whole name of the place. |
| `Region` | `region` | `West Gash Region` | You are in this region. |
| `Outdoors` | `cellIsExterior` | `yes`, `no` | You are outside. `Indoors` is the opposite. |
| `Wilderness` | `cellIsWilderness` | `yes`, `no` | You are outside of any town. |
| `Enemies here` | `cellHasHostileActors` | `yes`, `no` | There are enemies in this place. |
| `Enemies nearby` | `areaHasHostileActors` | `yes`, `no` | There are enemies around you. |
| `Water` | `cellHasWater` | `yes`, `no` | There is water in this place. |
| `Merchant` | `localMerchantType` | `Barter`, `Training` | Someone here offers this. With several, one person offers all of them. |
| `Music marker` | `musicMarker` | `Balmora` | You are near a [music marker](@/s3maphore/docs/getting-started/music-markers.md) with this name. |
| `At marker center` | `atMarkerCenter` | `yes`, `no` | You are close to the middle of a music marker. |
| `Near world music` | `nearWorldMusic` | `yes`, `no` | Something around you [plays music](@/s3maphore/docs/getting-started/music-in-the-world.md) of its own. |
| `Near object` | `nearObject` | `ex_dae_azura` | An object with this ID is near you. `Distance` below it says how near, in units. |
| `Near object match` | `nearObjectMatch` | `ex_dwrv` | The same, for any object that has this in its ID. |
| `Tileset share` | `tilesetShare` | `Dwemer` | This much of the place is made of these pieces. It is half, unless `Share` below it says otherwise. |
| `People nearby` | `peopleNearby` | `5` | So many people are around you. `Distance` below it says how near, in units. |
| `Map square` | `exteriorGrid` | `-3, -2` | You are in this square of the map. |
| `Time` | `timeOfDay` | `20 to 6`, `8pm to 6am`, `night` | It is between these hours. |
| `Part of the day` | `playlistTimeOfDay` | `night`, `morning`, `afternoon`, `evening` | It is that part of the day. |
| `Weather` | `weatherType` | `Rain`, `Ashstorm` | This is the weather. |
| `Quest` | `journal` | `a1_1_findspymaster 1 to 14` | The quest is at one of these stages. Without any, it has begun. |
| `Global variable` | `globalVariable` | `MyMod_Mood 3`, `MyMod_Mood 1 to 5` | A script or a dialogue result has set the variable to this. |
| `Kill count` | `killCount` | `mudcrab 10 or more` | So many of these have died. |
| `Is talking` | `isTalking` | `yes`, `no` | You are in a conversation. |
| `Talking to` | `talkingTo` | `Caius Cosades` | You are talking to this person. |
| `Talking to faction` | `talkingToFaction` | `Hlaalu` | You are talking to someone of this faction. |
| `Talking to class` | `talkingToClass` | `Guard` | You are talking to someone of this class. |
| `Talking to race` | `talkingToRace` | `Dark Elf` | You are talking to someone of this race. |
| `In combat` | `isInCombat` | `yes`, `no` | You are fighting. |
| `Enemy type` | `combatTargetType` | `npc`, `undead`, `daedra` | You fight one of this kind. |
| `Enemy contains` | `combatTargetMatch` | `dagoth` | The enemy's name has this in it. |
| `Enemy` | `combatTargetExact` | `Ordinator` | This is the enemy's name. |
| `Enemy class` | `combatTargetClass` | `Guard` | The enemy has this class. |
| `Enemy faction` | `combatTargetFaction` | `Hlaalu`, `Hlaalu 3 or more` | The enemy is in this faction, with one of these ranks. |
| `Fighting vampires` | `fightingVampires` | `yes`, `no` | An enemy is a vampire. |
| `Enemy level` | `combatTargetLevelDifference` | `5 or more levels`, `2 to 3 times` | The enemy's level is this much above yours, or this many times yours. |
| `Enemy stats` | `dynamicStatThreshold` | `health below 50%` | Every enemy has this much health, magicka or fatigue left. |
| `Health` | `normalizedHealth` | `below 50%` | You have this much health left. |
| `Magicka` | `normalizedMagicka` | `20% to 60%` | You have this much magicka left. |
| `Fatigue` | `normalizedFatigue` | `10% or less` | You have this much fatigue left. |
| `Movement` | `movementMode` | `sneaking`, `swimming`, `flying` | You move like this. |
| `Spell school` | `selectedSpellSchool` | `destruction` | The spell you have ready is of this school. |
| `Exploring` | `isExploring` | `yes`, `no` | You are not fighting. |
| `Object` | `objectExact` | `ex_hlaalu_b_01` | An object with this ID is here. `Tileset: Dwemer` asks for the pieces of a kind of building. |
| `Object type` | `typeCount` | `creature 3 or more` | So many objects of this kind are here. |
| `Object count` | `objectCount` | `above 1000` | So many objects are here. |
| `Water level` | `cellWaterLevel` | `below 0` | The water stands this high. |
| `Mod` | `staticContentFile` | `tribunal.esm` | The place has parts from this mod. |
| `Place tag` | `cellHasTag` | `caves` | The place has this FlexTag. |
| `Object tag` | `cellContainsTagged` | `shrines` | An object here has this FlexTag. |
| `Enemy tag` | `combatTargetTagged` | `bosses` | The enemy has this FlexTag. |
| `Mod tag` | `contentTag` | `landmass` | An installed mod has this FlexTag. |

A condition that also takes a distance or a share has it on a line of its own:

```text
When:
  Near object: ex_dae_azura
    Distance: 1500
```

Regions, factions, quests, classes and weathers can go by their name or their ID.

## When something is wrong

S3maphore says so when the game starts. The playlist window has it under **Add-ons > Problems**: which book, which line, and what would have worked. Everything is also in `openmw.log`.

A playlist with a mistake in its keys or conditions does not play at all, so that it is never heard where it does not belong. A song that is not there is only left out.

## From the game to a book

You can also make the playlist in the game. Press **Share** on any playlist in the window, then **As a songbook**. Copy the whole text, and paste it into the book in OpenMW-CS. If you keep playing that saved game with your mod, delete the playlist you made in the window: the one in the book has the same name.
