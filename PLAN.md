# LootRoute: plan

A WoW: Forever addon. You choose the items you want from AtlasLoot Forever, slot by slot. It gives you a ranked list
of places to farm: places with more of your items (and better drop rates) come first.

## Decisions (2026-12-21)

- Name: **LootRoute**.
- Data: read **AtlasLoot Forever** at runtime (the `AtlasLootClassic*` folders; Forever's extra content is in there).
  No copied data, no Questie.
- Route = a **ranked list of places**, not a travel path.
- Group size is ignored: drop chance is the plain drop rate.
- Item picking: a **wizard**, one page per slot ("which heads do you want to farm?").
- UI: **classic style**, built from Blizzard's own frame templates.
- Testing: Rob tests in game on his gaming PC; this Mac has no WoW. Here: lint, tests, and real AtlasLoot data.

## Status

| Phase | What | State |
|---|---|---|
| 0. Setup | Folder, `.toc` (Interface 16001), git, luacheck, tests, `package.sh` | Done |
| 1. Data layer | Read AtlasLoot dungeons/raids, factions, sets, drop rates; item → sources index | Done, tested on public AtlasLootClassic data |
| 2. Wizard + wishlist | Setup page, one page per slot, class/level filters, wishlist tab, add by link or set | Done, needs in-game test |
| 3. Scoring + route | Ranking, raids and lockouts, reputation, level filter | Done, needs in-game test |
| 4. Tracking | Auto-tick obtained items, run counter, wishlist line on item tooltips | Done, needs in-game test |
| 4b. Sets | Class + tier tags (T0–T3), T0.5 farmed via its T0 piece, "Ready to upgrade", hide other classes' sets | Done, needs in-game test |
| 4c. Specs | Spec page first in the wizard, items matched to specs by stats, spec badges and per-spec view toggles; T0.5 only for your own class | Done, needs in-game test |
| 4d. Fixes from first test (0.3.1–0.4.0) | Load AtlasLoot modules from the addon list, `/lr debug`, route groups items under each place, tabs lined up, BiS lists sort the wizard | Done, needs in-game test |
| 4e. Drop sound + phase (0.5.0) | Sound when a wishlist item drops, picker of game sounds; current-phase setting hides later raids, bosses, items and T0.5 | Done, needs in-game test |
| 4f. Tries, minimap, icon (0.6.0) | Count boss kills per wishlist item; optional minimap button; LootRoute's own icon (tools/make_icon.py) | Done, needs in-game test |
| 5. Next | Fixes from the first in-game test; waypoints to entrances; quest rewards if AtlasLoot Forever has them | To do |

## To check in game (first test)

1. `/lr` opens the window with no errors (install BugSack/BugGrabber to catch any).
2. The wizard's setup page says "AtlasLoot read N items from M places" with sensible numbers.
3. Forever-only dungeons (e.g. Alcaz Prison) show up as sources.
4. Head page lists only items you can wear, near your level, best first.
5. Route ranks a place with several of your items above one with a single item.
6. Raids: a saved raid shows "Saved this week". Reputation shows your current standing.
7. Looting a wishlist item ticks it off (chat message + "Got it").
8. Set pieces show tags like "Paladin T0.5"; your class's T0.5 pieces appear in the wizard and route to their T0 piece;
   other classes' T0.5 pieces don't appear.
9. Spec page lists your class's specs; slot pages show badges (e.g. "Prot / Ret") that look right for the items.
10. With Prot picked, the Main Hand page starts with AtlasLoot's Paladin Tank list (Sageblade first, marked "BiS Prot",
    Blade of Necromancy among them). The setup page says "... and N BiS lists".
11. Route: each place is followed by its items, one per line, with boss and chance. Route/Wishlist tabs sit level.
12. Phase 1: no MC/BWL/ZG/AQ/Naxx or world boss items in the wizard, no T0.5 pieces; Barrow Deeps, Hyjal and Onyxia
    items do show (`/lr debug` lists raids open / not out); `/lr phase 9` shows everything.
13. Drop sound: the button at the bottom left opens the list; clicking a sound plays it. Looting a wishlist item plays it.
14. Tries: kill a boss that drops a wishlist item; chat says "<boss> down: [item] (1 try)", the route and wishlist show
    "1 try". A wipe doesn't count; killing it again (new lockout) makes it 2.
15. Minimap button: off at first; tick "Minimap button" at the bottom; it appears with LootRoute's icon, drags around
    the minimap, left-click opens, right-click opens the wizard. The addons button and the addon list show the icon too.

## Open risks

- AtlasLoot Forever's source isn't public (CurseForge only). The reader is written against the public AtlasLootClassic
  it's based on and tested on that data. A copy of the AtlasLootClassic* folders from Rob's AddOns would let me run
  the same tests on Forever's real data.
- A public GitHub copy "AtlasLootOctoForever" turned out to be Turtle WoW data repackaged for the Forever client, not
  AtlasLoot Forever's data. Its dungeon/raid tables read fine (36 dungeons, 23 raids); its factions use a different
  format that LootRoute doesn't read. Not used for the default tests.
- BiS lists are read from AtlasLoot's `AtlasLootClassic_BiS` module by list name ("Paladin Tank BiS (Phase 0)"); the
  format comes from public notes on AtlasLoot Forever, not from the files themselves. `/lr debug` lists which were found.
- Spec matching reads "Equip:" tooltip lines in English; other client languages only get the base stats.
- Set classes/tiers are a table of Classic set IDs (Sets.lua). If Forever changed the T0.5 upgrade or added new
  class sets, those show as e.g. "T7 set" without a class until added to the table.
- Forever's phases are LootRoute's own list (Sources.PHASES), updated by hand as Blizzard opens raids. Raids are
  matched by name; if AtlasLoot spells a new raid differently it stays hidden (`/lr debug` shows which are open).
