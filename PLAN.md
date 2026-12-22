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

## Open risks

- AtlasLoot Forever's source isn't public (CurseForge only). The reader is written against the public AtlasLootClassic
  it's based on and tested on that data. A copy of the AtlasLootClassic* folders from Rob's AddOns would let me run
  the same tests on Forever's real data.
- A public GitHub copy "AtlasLootOctoForever" turned out to be Turtle WoW data repackaged for the Forever client, not
  AtlasLoot Forever's data. Its dungeon/raid tables read fine (36 dungeons, 23 raids); its factions use a different
  format that LootRoute doesn't read. Not used for the default tests.
- AtlasLoot Forever's best-in-slot lists live in an `AtlasLootClassic_BiS` folder I haven't seen. With it, the wizard
  could mark BiS items per spec on top of the stat matching.
- Spec matching reads "Equip:" tooltip lines in English; other client languages only get the base stats.
- Set classes/tiers are a table of Classic set IDs (Sets.lua). If Forever changed the T0.5 upgrade or added new
  class sets, those show as e.g. "T7 set" without a class until added to the table.
- AtlasLoot's "content phase" setting could mark some places "Not available yet" if Forever's phases differ.
