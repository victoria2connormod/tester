# New World

An open-source grand-strategy game prototype about building a society in a procedurally generated world. It takes inspiration from the 19th-century political and economic simulation genre; this project is independently written and does not include Victoria II code, art, or other proprietary assets.

## Run

1. Install Godot 4.x.
2. Open this folder as a project in Godot, or run `godot --path .`.
3. Use **Pause** or speeds **1x-5x** to control time. Press **Space** to pause or resume and **1-5** to select a speed. Use **New World** to generate another campaign, or select a land province to inspect it.

The calendar starts on January 1, 1836. Speed 1 advances one game day per real second; each higher speed doubles the rate, up to 16 days per second. The game starts paused. Every campaign generates 1-8 independently named civilizations, depending on land area. The **Province**, **Population**, and **Civilizations** tabs show province resources and terrain, civilization totals, and population groups.

Each province records every profession, split into population entries for its local culture and religion combinations. The **Population** tab combines entries into six profession totals, with culture and religion breakdowns for each category. **Open Population Ledger** displays the detailed entries in a spreadsheet; click any column heading to sort it. Columns include profession, social stratum, culture, religion, ideology, population, literacy, and militancy. Groups grow monthly; literacy and militancy also update over time. Province and civilization population totals are recalculated from those entries.

## Current scope

This is a small playable foundation rather than a complete grand-strategy game. Advanced economy, migration, political movements, diplomacy, warfare, save/load, and mod support are future work. Choose a license before inviting contributions or redistributing the project.