# Fantasy Idle

Mobile idle game in classic fantasy style, built with **Godot 4** (Compatibility renderer, 2D, portrait, GDScript).

## Prototype: tap-to-fight, Goblin Warrens floors 1–10

- **Full-screen fight area** with a thin resource bar on top. Up to **3 monsters** are on screen at once: tap one to hit it (a tap on empty ground hits the nearest). Adventurers focus the oldest monster.
- **Bottom bar:** up to 4 quick buttons (customise with *Menu → Setup pins*) and the **Menu** button, which opens a semi-transparent overlay grouped into Permanent (locked placeholders for later systems), This Prestige (Gear, Adventurers, Furnace) and Miscellaneous (Stats, Admin).
- **Floor controls** on the right edge: up/down arrows and Auto (climb) / Stay (farm).
- **Floors 1–10** of Goblin Warrens with the design doc's monster mix (odd floors 80/20, even floors 50/50): Cave Rat → Goblin Scavenger → Spearman → Archer → Brute → Shaman.
- **Floor 10 guardian:** Goblin Elite, 10× health, 30-second timer. If time runs out you drop to floor 9; press *Challenge the Goblin Elite* when ready. Beating it gives a Goblin Soul.
- **Drops:** every kill gives gold, Goblin essence and XP. XP fills the shared **party level** bar (+4% damage per level, capped at 30).
- **Adventurers:** the Squire (100 gold) auto-attacks; the Archer unlocks after. Level them with gold.
- **Gear:** Sword (tap damage), Ring (crit chance), Amulet (party damage), Banner (gold found). Later levels also cost green crystals.
- **Furnace:** refine 10 essence into 1 green crystal.
- **Offline progress:** adventurers keep fighting and climbing while the game is closed, up to **12 hours** (24 hours with premium). They never fight the guardian offline.
- **Admin** (for testing, in the menu): premium toggle, skip forward X days with N check-ins per day, add gold/essence/crystals, reset progress.
- Progress saves every 10 seconds and on close (`user://save.json`).

All art is placeholder pixel sprites drawn in code (`scripts/monster_view.gd`).

## Run it (Windows)

1. Install **Godot 4.6 or newer** (standard build, not .NET) from https://godotengine.org/download/windows/.
2. Get the code:
   ```
   git clone https://github.com/trevd3v/Fantasy-Idle.git
   cd Fantasy-Idle
   git checkout claude/project-thread-ur4qdo
   ```
   (After the PR is merged, `main` is enough.)
3. Open Godot → **Import** → select `project.godot` in that folder → **Import & Edit**.
4. Press **F5** (or the ▶ Play button). The window opens in portrait size; click to tap.

## Files

| Path | What it is |
| --- | --- |
| `scripts/game_data.gd` | All tuning numbers: monsters, floor mix, gear, adventurers, costs |
| `scripts/game_state.gd` | Autoload `GameState`: combat, rewards, purchases, offline progress, save/load |
| `scripts/main.gd` | Builds the portrait UI in code and wires it to `GameState` |
| `scripts/monster_view.gd` | Placeholder pixel monster drawing, HP bar and hit effects |
| `scripts/pixel_icon.gd` | Placeholder pixel icons for buttons |
| `tests/balance_sim.gd` | Headless balance sim + offline checks |

## Balance check

```
godot --headless --path . -s res://tests/balance_sim.gd
```

Simulates a player tapping 3 times a second and buying greedily, then checks offline caps. Current result: Squire hired at about 4 minutes, floor 10 at about 6 minutes, Goblin Elite beaten at about 11 minutes.
