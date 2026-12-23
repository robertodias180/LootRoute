# LootRoute

A WoW: Forever addon. Pick the items you want (slot by slot, from AtlasLoot's loot tables) and LootRoute tells you
where to farm them, best place first. A dungeon that drops three of your items ranks above one that drops one; drop
rates count too.

Needs **AtlasLoot Forever** (the `AtlasLootClassic` folders) with its Dungeons & Raids module enabled.

## Install

1. Run `./package.sh` (or take `dist/LootRoute-<version>.zip`).
2. Unzip it into your game's `Interface/AddOns` folder, so you get `Interface/AddOns/LootRoute/LootRoute.toc`.
3. Start the game (or `/reload`).

## Use

- `/lr` opens the window. The minimap's addon button (compartment) does too.
- **Choose items...** opens the wizard. First pick the **specs** you want to play (one or more, e.g. Protection
  and Retribution), then sources and level filter, then one page per slot (head, neck, shoulder, ...). Each slot
  shows items for all your specs, best item level first, with badges like `Prot / Ret` showing which specs an item
  suits; untick a spec at the top of the page to hide items that only suit it. Only items your class can wear.
  Specs are matched by stats (strength/attack power for melee, spell damage for casters, healing/mp5 for healers,
  defense for tanks); "Equip:" lines are read in English.
- **BiS first**: with AtlasLoot Forever's BestInSlot module ("Forever Phase 0 Pre-BiS"), each slot lists the BiS
  items of your specs first, marked `BiS Prot` or `#3 Ret` (their place on AtlasLoot's list). Items on a list always
  show, even crafted or quest items AtlasLoot has no drop for. A spec without a list of its own uses one of the same
  role (e.g. rogue Assassination uses Combat).
- **Route** tab: *Farm* (dungeons, ranked by expected wanted drops per run), *This week* (raids and world bosses,
  with lockouts), *Reputation* (what's ready to buy, how many standings to go), *Not yet* (too low level).
  Under each place, every item on its own line with the boss that drops it and the chance per run.
- **Wishlist** tab: everything you picked, with its best source. Add one item by shift-clicking it into the box,
  or a whole tier/dungeon set with **Add a set...**.
- **Set pieces are tagged** with class and tier, e.g. `Paladin T0.5`, `Mage T1` (class-coloured), in the
  wizard, the wishlist, the route and item tooltips. Dungeon sets can be worn by anyone; the wizard has an option
  to hide other classes' set pieces.
- **Tier 0.5** pieces come from an upgrade quest that takes the tier 0 piece of the same slot, and only your own
  class's set can be upgraded. So for your class the route sends you to farm that T0 piece ("farm X, then do its
  upgrade quest"); once you own it, the piece moves to *Ready to upgrade*. Other classes' T0.5 pieces aren't offered.
- Items are ticked off automatically when they show up in your bags, bank or equipment.
- **Drop sound**: when a wishlist item drops (your loot window or a group roll) or lands in your bags, LootRoute
  plays a sound and says so in chat and on screen. Pick the sound with the **Drop sound** button at the bottom of the
  window (or `/lr sound`): click a sound to hear it and choose it, or pick "No sound".
- **Tries**: every kill of a boss that drops an item on your list counts a try for it (seen when the boss dies near
  you, or when your group wins the encounter; wipes and trash don't count). The count shows on the route, the
  wishlist and the item tooltip, and "got X after 7 tries!" when it drops. `/lr tries` lists them;
  `/lr tries <item link> <n>` sets one by hand (e.g. for kills before 0.6.0).
- **Minimap button** (optional, off by default): tick *Minimap button* at the bottom of the window, or `/lr minimap`.
  Left-click opens LootRoute, right-click the item wizard, drag to move. LootRoute is in the addons button by the
  minimap either way.
- **Phase**: set the content phase your realm is on (setup page, or `/lr phase 1`). Raids, bosses and items from
  raids not out on WoW: Forever are hidden. Phase 1 (December 2026) is every 5-player dungeon with all its bosses plus
  The Barrow Deeps, Hyjal Summit and Onyxia's Lair; Molten Core and the other Classic raids, world bosses and the T0.5
  upgrade quests aren't out. Phase 9 shows everything. The list is `Sources.PHASES` in `Core/Sources.lua`.

Commands: `/lr wizard`, `/lr add <item link>`, `/lr sources <item link>`, `/lr reload`, `/lr phase <n>`, `/lr sound`, `/lr tries`, `/lr minimap`, `/lr debug` (what
LootRoute sees, for bug reports).

## How the ranking works

For each place, every wanted item gets its chance to drop in one run (AtlasLoot's drop rate; if two bosses drop it,
both chances combine). Places are ranked by the sum of those chances: the expected number of wanted items per run.
The route also shows the chance of getting at least one per run and roughly how many runs give a 50% chance.
When AtlasLoot has no drop rate, LootRoute guesses 10% for a boss and 1% for trash and marks it `?%`.

## Development

```sh
./check.sh               # luacheck + tests (needs luajit and luacheck, see the script)
tests/fetch_upstream.sh  # downloads public AtlasLootClassic data so the real-data tests run
ATLASLOOT_DIR=/path/to/AddOns luajit tests/run.lua   # test against your own AtlasLoot Forever copy
```

- `LootRoute/Core`: data and logic. `Sources.lua` reads AtlasLoot at runtime (never copies its data),
  `Scoring.lua` is the pure ranking, `Tracker.lua` handles loot, runs, lockouts and reputation.
- `LootRoute/UI`: windows built from Blizzard's own templates (classic look).
- `tests/`: ranking tests, reader tests with a fake AtlasLoot, the reader against real AtlasLoot files, and a
  smoke test that clicks through the windows with a fake frame API (it can't check looks, only Lua errors).
