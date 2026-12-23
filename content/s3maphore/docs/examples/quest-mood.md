+++
title = "Let Your Quest Set the Mood"
description = "Change the music from a dialogue result or a script, with one global variable."
weight = 25

[extra]
api_docs = true
kind = "example"
+++

Anything in your plugin that can set a global variable can change the music.

1. In OpenMW-CS, open **Mechanics → Globals** and add `MyMod_Mood`, a short that starts at `0`.
2. In the result of a dialogue line, or anywhere in a script, set it:

   ```text
   set MyMod_Mood to 3
   ```

3. Give a playlist the condition. Players and authors can do so in the playlist window, with **+ Rule** and **A global variable is...**. In a playlist file it is:

   ```lua
   ---@type S3maphorePlaylist[]
   return {
       {
           id = 'MyMod/Dread',
           priority = PlaylistPriority.Special,
           interruptMode = INTERRUPT.Override,
           condition = When.globalVariable { MyMod_Mood = 3 },
       },
   }
   ```

4. Put the songs in `Music/MyMod/Dread/`.

The music follows within about half a second of the line, even while the dialogue is still open. When the quest is done, `set MyMod_Mood to 0` gives the music back to every other playlist.

`PlaylistPriority.Special` puts it before every other playlist, battle music too. `INTERRUPT.Override`, in the window *Start at once, cutting off other music*, has it start and stop without waiting for the end of a song.

One variable can carry as many moods as you like, with a playlist for each value. To cover several, use a range: `When.globalVariable { MyMod_Mood = { min = 3, max = 5 } }`.

If nothing happens, open the playlist window and look at **Problems** on its Add-ons page: a variable whose name is misspelled is listed there with the playlist that asks for it.
