# New World

An open-source grand-strategy game prototype about building a society in a procedurally generated world. It takes inspiration from the 19th-century political and economic simulation genre; this project is independently written and does not include Victoria II code, art, or other proprietary assets.

## Run

1. Install Godot 4.x.
2. Open this folder as a project in Godot, or run `godot --path .`.
3. Use **Pause** or speeds **1x-5x** to control time. Press **Space** to pause or resume and **1-5** to select a speed. Use **New** to generate another campaign, or select a land province to inspect it.

The calendar starts on January 1, 1836. Speed 1 advances one game day per real second; each higher speed doubles the rate, up to 16 days per second. The game starts paused. Every campaign generates 1-8 independently named civilizations, depending on land area. A full-width top navigation switches between **Province**, **Population**, **Nations**, **Economy**, and **Warfare** panels while keeping the map in view. The map selector switches between political, terrain, industry, and war views. Layout and scrollable panels adapt to smaller windows.

Each province records every profession, split into population entries for its local culture and religion combinations. The **Pops** tab combines entries into six profession totals, with culture and religion breakdowns for each category. **Open Population Ledger** displays the detailed entries in a spreadsheet; click any column heading to sort it. Columns include profession, social stratum, culture, religion, ideology, population, literacy, and militancy. Groups grow monthly; literacy and militancy also update over time. Province and civilization population totals are recalculated from those entries.

The monthly economy models nine goods, resource extraction, farms, workshops and lumberyards, production recipes, global stocks and demand-driven prices, population needs and fulfillment, savings, taxation, government administration, education and military costs, and needs-influenced population growth and militancy. Armies draw grain and tools from the shared market; mobilization, upkeep, and losses affect the national budget and available workforce. In **Econ**, set the player nation's poor, middle, and rich tax rates (0-50%) and review its treasury, budget, and world market. On the **Province** tab, build industry in your own provinces; mines require a mineral deposit and lumberyards require forest terrain. Markets and budgets update monthly.

The **War** tab supports one active neighboring war per country, reserve mobilization, marching across friendly provinces, and monthly battles for adjacent provinces. Terrain affects defense; combat removes soldier population, raises war exhaustion and militancy, and can transfer province ownership. Computer opponents may counterattack during war. White peace ends a war without changing borders. The campaign objective is to capture three foreign provinces by 1846.

Run the focused checks with `godot --headless --path . --script res://tests/economy_simulator_test.gd`, `godot --headless --path . --script res://tests/military_simulator_test.gd`, `godot --headless --path . --script res://tests/campaign_loop_test.gd`, and `godot --headless --path . --script res://tests/layout_test.gd`.

## Current scope

This is a small playable foundation rather than a complete grand-strategy game. Migration, political movements, deeper diplomacy and peace terms, multi-army fronts, save/load, and mod support are future work. Choose a license before inviting contributions or redistributing the project.