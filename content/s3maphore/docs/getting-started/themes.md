+++
title = "Character Themes"
description = "Music that plays while you talk to someone."
weight = 35

[extra]
api_docs = true
kind = "guide"
+++

A theme plays while you talk to someone: one person, or anybody of a faction, class or race. It starts when the conversation opens, and the music of the place comes back when it closes. You can add your own without writing anything.

## With folders

1. Find the ID of the person. In OpenMW-CS it is the *ID* column of the *NPC* table, or of the *Creature* table for someone like Vivec. In the game, open the console with `~` and click them: the ID is at the top.
2. In your mod, make a folder `music`, in it a folder `themes`, and in that one a folder with that ID as its name.
3. Put one or more songs in it.

```text
music/
    themes/
        caius cosades/
            the-spymaster.mp3
        temple/
            hymn.mp3
            another-hymn.mp3
        dark elf/
            ashes.mp3
```

That is all. Capital letters do not matter, but spaces and everything else do. Folders inside it only help you sort: every song in them counts.

The folder of a faction, a class or a race works the same way, with the ID it has in OpenMW-CS. When several fit, the person comes first, then their faction, their class and their race. So above, Caius Cosades has his own theme, a priest of the Temple has the hymns, and any other Dark Elf has the ashes.

## In the playlist window

Every folder is a playlist in the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md), under **Explore**. There you can give it other songs, listen to them, switch it off, or add rules, such as one that only plays the theme at night.

You can use the same rules in any other playlist. They are under **Who you are talking to** when you add a rule, and **Choose** lists everyone your game knows by name:

- You are talking to someone
- You are talking to... (people)
- You are talking to a member of... (a faction)
- You are talking to someone of the class...
- You are talking to someone of the race...

For a playlist you make yourself, set **Importance** to *Who you talk to* and **When another could play** to *Start at once, cutting off other music*. Otherwise it waits for the song that is playing to end, as any other playlist does.

## Good to know

- Buying, selling, training and the like are part of the conversation, so the theme goes on. What people call out as you walk by is not.
- A theme never plays in a fight: battle music goes first.
- After the conversation, the music of the place starts with another song. It cannot go on where it was.

## When it does not play

Open the **Add-ons** page of the playlist window and look for **Problems** at the top of the list. It names a folder that is nobody's ID, a folder without songs, and songs that are in `themes` but in none of its folders. A playlist with a rule for people who are not in your game is named too.

Then open the theme itself while you are not talking to anyone: the line under its name says why it is quiet.

## In a playlist file

```lua
return {
    {
        id = 'my-mod/caius',
        priority = PlaylistPriority.Theme,
        interruptMode = INTERRUPT.Override,
        randomize = true,
        condition = When.talkingTo { 'caius cosades' },
    },
}
```

The rules are described under [Conversation Rules](@/s3maphore/docs/api/rules/conversation.md).
