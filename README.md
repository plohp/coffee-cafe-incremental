# Coffee Cafe Incremental (Godot 4 Vertical Slice)

A cozy active incremental cafe game inspired by *Bookstore Incremental*, built in **Godot 4.3+ (GDScript)** with zero external asset dependencies so you can open and play immediately.

## How to Run
1. Open **Godot 4.3+** (standard GDScript version).
2. Click **Import** and select `project.godot`.
3. Press **F5** (Play).

## Gameplay Loop
- **Hover over Brewers** (Drip Brewer, Espresso Bar, Matcha Whisk) to brew drinks onto the **Pickup Counter**.
- **Customers** walk in, pick up their desired drink from the counter, and line up at the **Cash Register**.
- **Hover over the Cash Register** to ring up guests and earn cash (`+$` / `LATTE ART CRIT!`).
- Press **`Tab`** (or click **Skill Tree**) to open the pannable branching Skill Tree:
  - Unlock **Espresso Bar** (Caramel Latte) & **Matcha Whisk** (Matcha Latte)
  - Hire **Junior Baristas** & **Cashiers** for passive automation
  - Upgrade **Barista Focus**, **Single-Origin Beans**, **Latte Art Mastery**, **Wider Pickup Counter**, **Cozy Plants & Lo-Fi**, and **Local Coffee Bloggers** (2x paying Critics)
- **Dynamic Weather** cycles automatically between *Sunny Morning*, *Cozy Rain* (+30% drink value), and *Morning Rush* (1.75x customer flow).
- Progress auto-saves to `user://cafe_incremental_save.json` every 15 seconds and on every upgrade purchase.

## Project Structure
- `scripts/autoload/game_state.gd` — Economy, upgrade registry, stat formulas, weather cycle, and JSON save/load.
- `scripts/data/menu_item_data.gd` & `upgrade_data.gd` — Data-driven `Resource` definitions.
- `scripts/entities/station.gd` — Reusable hover-boosted Brewer / Register station.
- `scripts/entities/pickup_counter.gd` — Visual drink stock & capacity display.
- `scripts/entities/customer.gd` — Customer state machine, speech bubbles, and Critics.
- `scripts/ui/skill_tree_panel.gd` — Pannable branching skill tree UI.
- `scripts/main.gd` & `scenes/main.tscn` — Cafe floor orchestrator and HUD.
