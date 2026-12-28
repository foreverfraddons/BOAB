# B.O.A.B. - Bag of All Bags

> **All rights reserved.** You may install B.O.A.B. (Bag of All Bags) and use it for your own play. Copying, changing or reusing its code, designs, artwork or texts, or uploading it anywhere else, is not allowed without written permission. See [LICENSE](LICENSE).

A bag addon for **World of Warcraft: Forever**. All your bags in one window - sorted, grouped and searchable - plus your bank, your other characters' bags and banks, and your guild bank, from anywhere.

## What it does
- **One bag window** instead of the game's bags: items grouped into sections (equipment, consumables, trade goods, junk...), sorted the way you like, with a search box (name, type, quality, item level...), a bag bar, a reagent bag box and one-click junk selling. Sorting only changes how the window shows your items - nothing in your real bags is moved.
- **Free grid with sections:** turn Sorting off and every item stays where you put it. Tick the sections you still want, built-in ones or your own; everything else stays in one grid.
- **Boxes for your bags:** your quiver, ammo pouch, soul bag, herb bag or any other bag in a box of its own that says when it's full or runs low - as its slots, one line with a gauge, a dial, or drawn arrows, bullets and shards. Drag any of them anywhere in your bag and pull its corner to resize it: it snaps to the slots, and your items make room. Click one to see its slots, and one button brings your chosen look back. They have a settings tab of their own, Ammo bag, with **Overfill Protection**: it stops you from buying more ammo than your quiver or pouch has room for.
- **Your look:** pick a theme for every window (B.O.A.B.'s own, Horde, Classic, Fel, or following EllesmereUI's colours) or choose all the colours yourself. Slot size, spacing, roundness, columns; resize the window from its corner.
- **Search that finds it anywhere:** type in the search box and a list shows what's in your bags, your bank and on your other characters of the same realm and ruleset. Click an item to light it up; with EverArrow a button leads you to the nearest bank, with AltOrders a button orders it from the character that has it. The Search tab in the settings decides where it looks, how long the list is and how dark everything else gets.
- **Looting tab**, eight parts you switch on one by one: your own loot window, filters that leave what you don't want on the body or delete it, roll windows with everybody's name in their class colour and a warning when you're about to miss a roll, warnings before your bags are full, a helper that asks what to give up when something won't fit, delete suggestions that keep off everything a quest, your professions or your class can use, what every item is for, and (with ForeverDB) how often it drops, who drops it while you hold Shift (the closest to you first, with the distance) and what it sells for.
- **A setup guide for new characters:** every new character starts with fresh settings and a walk through everything B.O.A.B. does. Each step has the real switches in it, so you set your bags up while you look at them. You can also copy another character's settings instead, or see the guide again from the settings.
- **Settings you can search:** type in the box at the top of the settings and click a suggestion: it opens the right tab and lights the setting up.
- **Bank from anywhere:** every visit to a banker is remembered, so you can look through your bank wherever you are. At the banker its own bank window replaces the game's, with **boxes and tabs** you make for sets, materials or collectables, drag-to-file, and tracked item counts along the bottom.
- **Every character:** your other characters' bags and banks (as they were the last time you played them) and their gold - hover your gold for the total on your ruleset (Normal, PvP, Roleplay, RP-PvP, Hardcore are told apart automatically).
- **Guild bank** from anywhere, with its gold and log.
- **Per character:** every setting, plus sections, active bar, bank boxes, tracked items and currencies. One switch makes them the same on all your characters, and a button copies another character's settings.
- Key list, tracked currencies, coloured gold / silver / copper, renamable windows.

## Using it
- `/boab` - open / close your bags (the game's bag keys and buttons open it too)
- `/boab bank` - your bank (and your other characters' banks)
- `/boab gbank` - your guild bank, `/boab glog` - its log
- `/boab setup` - the setup guide
- `/boab options` - the settings: they slide out of the side of your bags (or click the gear)
- `/boab on` / `/boab off` - use B.O.A.B. or the game's own bags
- `/boab minimap` - show / hide the minimap button

## Repository
- `CCBOAB/` - the addon folder (install it as `Interface\AddOns\CCBOAB`).
- `.pkgmeta` - packaging for CurseForge; `.github/workflows/` - a syntax check on every push and a release workflow run by hand.
