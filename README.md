# B.O.A.B. - Bag of All Bags

> **All rights reserved.** You may install B.O.A.B. (Bag of All Bags) and use it for your own play. Copying, changing or reusing its code, designs, artwork or texts, or uploading it anywhere else, is not allowed without written permission. See [LICENSE](LICENSE).

A bag addon for **World of Warcraft: Forever**. All your bags in one window - sorted, grouped and searchable - plus your bank, your other characters' bags and banks, and your guild bank, from anywhere.

Works **on its own** or **inside [Command Center](https://github.com/foreverfraddons/CommandCenter)** (it shows up there as a tool, with its own tile, dock icon and settings).

## What it does
- **One bag window** instead of the game's bags: items grouped into sections (equipment, consumables, trade goods, junk...), sorted the way you like, with a search box (name, type, quality, item level...), a bag bar, a reagent bag box and one-click junk selling. Sorting only changes how the window shows your items - nothing in your real bags is moved.
- **Your look:** slot size, spacing, roundness, colours, backgrounds, columns; resize the window from its corner.
- **Bank from anywhere:** every visit to a banker is remembered, so you can look through your bank wherever you are. At the banker its own bank window replaces the game's, with **boxes and tabs** you make for sets, materials or collectables, drag-to-file, and tracked item counts along the bottom.
- **Every character:** your other characters' bags and banks (as they were the last time you played them) and their gold - hover your gold for the total on your ruleset (Normal, PvP, Roleplay, RP-PvP, Hardcore are told apart automatically).
- **Guild bank** from anywhere, with its gold and log.
- **Per character:** boxes, tracked items, bank sorting and tracked currencies.
- Key list, tracked currencies, coloured gold / silver / copper, renamable windows.

## Using it
- `/boab` - open / close your bags (the game's bag keys and buttons open it too)
- `/boab bank` - your bank (and your other characters' banks)
- `/boab gbank` - your guild bank, `/boab glog` - its log
- `/boab options` - the settings: they slide out of the side of your bags (or click the gear)
- `/boab on` / `/boab off` - use B.O.A.B. or the game's own bags
- `/boab minimap` - show / hide the minimap button

Inside Command Center the same things are under Tools > B.O.A.B. and `/ccenter boab`, `/ccenter bank`, `/ccenter gbank`, `/ccenter glog`.

## Repository
- `CCBOAB/` - the addon folder (install it as `Interface\AddOns\CCBOAB`).
- `.pkgmeta` - packaging for CurseForge; `.github/workflows/` - a syntax check on every push and a release workflow run by hand.
