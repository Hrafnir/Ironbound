# Ironbound

A single-player, turn-based mercenary RPG made in Godot 4.8. The Grey Wolves have sworn to free the prisoners of Wolfscar. The Jarl holds the mountain pass, your soldiers expect pay tomorrow, and one of them has a brother in the cells.

[**Play Ironbound in your browser**](https://hrafnir.github.io/Ironbound/) · [Download the game](https://github.com/Hrafnir/Ironbound/releases/latest)

![The Grey Wolves in the Highlands](screenshots/Highlands.png)

## Play

**[Play online](https://hrafnir.github.io/Ironbound/)** in a desktop browser with WebGL 2 and a mouse. Share that same link with friends. The initial download is about 75 MB before browser compression. Each player has a separate campaign in their browser profile. Clearing site data or playing in private mode can erase progress. Desktop and browser saves are separate.

**Offline browser** — Extract the entire [browser ZIP](https://github.com/Hrafnir/Ironbound/releases/download/v0.4.0/Ironbound-0.4.0-Browser.zip) and open **Play Ironbound.html**. Keep the assets folder beside it. Support for local files varies by browser.

**Godot desktop** — Import **project.godot** into Godot 4.8 and press **F5**. You can also download **Ironbound.pck** from Releases and run `godot --main-pack Ironbound.pck` using Godot 4.8.

The game keeps a single campaign in `user://ironbound.save`, including the current battle, active oath and enemy turn. On macOS this is under `~/Library/Application Support/Godot/app_userdata/Ironbound/`. Starting a new campaign replaces that save after confirmation.

## Your first contract

1. In Stoneford, choose **Take contract** to review **Bridge Watch**. You can back out before signing.
2. Pick **Fight without an oath** for a straightforward first fight, or choose a bonus objective. For **The Champion**, click a portrait to name a fighter who must survive and kill at least one foe. A broken oath costs morale even if you win.
3. Use **Swap positions** before your first order to change your formation. Try keeping Runa behind the front line. Her long shot reaches six hexes. Leif can attack over an ally with his spear.
4. Select a mercenary, then click a teal hex to move. Hover over an enemy to preview accuracy and damage. A red outline marks a legal attack. Each mercenary has a separate pool of action points. You can switch between them at any time during your turn.
5. Afterward, click a portrait with a gold star to spend a talent point. Rest at camp, replenish rations at **Trade**, then select the next contract on the map.

## Your mercenaries

Click a portrait beneath the map. A gold star means that fighter has a choice to make.

* **Training** begins with two points. Spend them on Might, Vigor, Finesse, Agility or Nerve. Each recruit also has a personal memory with two permanent outcomes. Runa can learn to read the wind for accuracy or wait for a clear shot for better critical hits.
* **Talents** unlock when you earn your first level. Each level up to 12 grants one talent point and one attribute point. The six core talents are available to every weapon family.
* **Disciplines** branch from Parry, Lightfoot, Hawkeye and Battle Cry. At level 3, take the first node in Warden, Raider, Hunter or Captain. At level 4, pick one branch of that discipline once the matching attribute reaches rank 2. For instance, a Hunter with Long Reach may choose extra damage from elevation or hamper an enemy’s next turn with a special hit.
* **Weapon mastery** records up to three hits per victory with each weapon family. At 4, 10 and 18 marks, that fighter gains +2 accuracy, +3% critical chance and +1 damage respectively while using that family. Switch weapons freely without losing practice.

![Runa choosing a memory](screenshots/Training.png)

## The road to Wolfscar

Switch between **The Valley**, **Highlands** and **Tidelands** above the map. The wolf marks your current province. Selecting a place previews the route. Right-click on the map to return to your position. The six towns offer contracts and each of the ten frontier posts awards two renown on its first visit.

| Travel order | Trade-off |
| --- | --- |
| Road | Follow the shortest road, favoring the safer path on a tie. |
| Escort | Pay guides to avoid ambushes. |
| Forced | Save up to a day and use half rations rounded up. Lose healing on the road and face greater ambush risk. |

A company can hold three **pacts**. Invest in Pinefall for daily income, keep Crow Tower’s scouts for safer travel or fund the healers at Saint’s Rest to regain health during battles. Revisit a post to give up its pact. Local services can be purchased independently. Only one battle preparation and one cargo can be active at a time.

**Try a delivery** at Kestrel Quay. Pay the 20 gold bond, bring silk to Grey Abbey within three days and collect 135 gold. The Valley tab selects the destination while the cargo is aboard. Check the deadline before camping.

![Kestrel Quay on the tidal coast](screenshots/Tidelands.png)


A normal day costs wages and one ration per mercenary. Travel heals up to 4 health per day if you have food. Camp restores more health. A missed payroll or food shortage costs 15 morale each. If morale reaches zero or the last mercenary dies, the company disbands.

Your first victory in each settlement earns extra renown. Crown reputation lowers equipment prices, the Commons reduce the cost of rations, and the Church improves camp healing. The chronicle records those relationships and your history of kept and broken oaths.

At 60 renown the company can storm Wolfscar. Defeat the Jarl and his entire guard to free the prisoners. After victory, choose **Keep playing** to use your final spoils, hunt for missing relics and take two more contracts in the pass. The company still needs pay and food. You can also end the story there and try a new campaign.

## The quartermaster

Press **I** between battles. Every mercenary can wear 16 separate pieces. Store a weapon, shield or coat on one person and it belongs to them until you move it. The stash is shared. Armor layers, weapons and accessories all contribute to combat. Your company starts with nine spare pieces. Try putting the Watch Mantle and Watch Kit on one mercenary for the Stoneford bonus.

**Try on** previews a piece on the selected mercenary before you commit. Click the figure or press **V** for a head-to-toe view. On your turn in battle, use **Inspect** to examine the selected fighter without spending action points. The same 16 layers are drawn on the field, where small details like rings are harder to see.

![Runa with a shortbow and a weathered kettle helmet](screenshots/Runa.png)

![Company equipment and regional sets](screenshots/Inventory.png)

* **Stash** lets you pick an item and see the resulting stats on the left. Green and red numbers show the change. **Compare all** previews the same item on the entire company. Double-click to equip or remove an item. You can also drag it to a portrait, its matching slot or the stash. Selling requires confirmation.
* **Company** lists equipment other mercenaries are wearing. Select the recipient above, then the item to transfer. You can inspect the cost to its previous wearer. Displaced pieces return to the stash. A fallen mercenary’s gear is recovered.
* **Merchant** offers 12 pieces per day, including local specialties. You can buy directly into an empty or occupied slot or reserve an item for later. **Forge** improves an equipped weapon or chest piece by two damage or five armor per tier, up to tier three. The improvement travels with the item.
* **Collection** records 200 equipment designs and 12 relics separately from their quality rolls. Stars mark discoveries, which stay recorded after a sale. Use **Missing** to plan your next trip. Search with **F** by name, town, set, stat, slot, quality or wearer. Click an empty slot to narrow the list. Use the mouse wheel or arrow keys to page through it.

Each victory brings two to four pieces. A kept oath adds a local reward. More difficult contracts improve the odds of finding a relic. **Loot** shows the latest battle’s unassigned spoils. Each settlement has two relics. When possible, finding a duplicate first awards its undiscovered local counterpart.

### Build a fighting kit

* The 16 slots are weapon, off hand, head, shoulders, cloak, neck, chest, padding, arms, hands, belt, legs, feet, ring, charm and pouch.
* Bows take quivers. Swords, spears and the fallback belt knife can use a shield. An axe occupies both hands. When the new weapon conflicts with the off hand, the off-hand item returns to the stash.
* Stay at 25 weight or less for 6 AP and two basic attacks per turn. At 26–35 weight you have 5 AP, enough for an attack and Guard. Above 35 you have 4 AP.
* Ward prevents up to three damage from each hit, leaving at least one. Mend restores up to three health at the start of a new round. Critical hits add 50% damage. Gear can grant up to 40% critical chance and 60% armor penetration. Mailbreaker adds another 50 percentage points of penetration, up to 100% total.

| Regional set | Two pieces | Four pieces, in addition |
| --- | --- | --- |
| Stoneford Watch | +2 defense | +1 ward |
| Iron Crag Smiths | +3 armor | +2 power |
| Brookstead Scouts | +3 accuracy | +6% critical chance |
| Grey Abbey Wardens | +6 morale | +1 mend |
| Brinehaven Raiders | +6% armor penetration | +2 accuracy and +1 power |
| Wolfscar Guard | +2 defense | +4% critical chance and +1 power |

The game upgrades previous saves, including unfinished battles. Veterans receive unspent attribute points for every level earned and can choose their memory. Existing training, weapon and armor upgrades, wounds and campaign progress are preserved. The new format includes the stash, individual gear, stock, discoveries and latest spoils. Earlier builds cannot read the new format.

## Orders

![The Grey Wolves at Bridge Watch](screenshots/Battle.png)

| Control | Action |
| --- | --- |
| Left click | Select, move, attack or confirm an order |
| Right click | Cancel a special order, return to your location or close a panel |
| I | Open or close inventory between battles |
| V | Inspect a mercenary in inventory or on your turn in battle |
| 1–6 | Choose a mercenary on the map, in inventory or in battle |
| Tab | Cycle through mercenaries who still have AP |
| Q / W / E | Basic attack, weapon skill, guard |
| Space | End your turn |
| H / M | Contextual help, toggle sound |
| Esc / F11 | Menu or back, toggle fullscreen |

Basic attacks cost 3 AP, skills 4 AP except the belt knife’s 2 AP Quick thrust, and Guard 2 AP. An uphill step or a step into mud usually costs 3 AP. Leaving an adjacent enemy costs 1 extra AP. High ground grants +10 accuracy against lower targets. In melee an adjacent ally can help you flank, adding 12 accuracy and 3 damage. Guard reduces incoming accuracy and damage, and a missed melee attack can draw a counterstrike.

Armor is repaired after battle. A first fall leaves a permanent scar and reduces maximum health by 4. A second fall is fatal. The dead stay in the company records and cannot be recruited again.

## Project notes

The campaign has three provinces, six towns, ten frontier posts, two freight routes, eleven campaign contracts, two optional postgame patrols, three optional oaths, eight recruitable characters, 18 talents, six story events and three battlefield environments. The art direction and built-in Imagegen prompts are in [art/prompts.md](art/prompts.md). Original instrumental music and effects were created with Sound and mixed for the game. Runtime audio is in [audio](audio/).

From this folder, with Godot 4.8 on the command line, run the following to import, test and build a desktop resource pack.

```sh
godot --headless --import
godot --headless -s res://tests/catalog_test.gd
godot --headless --fixed-fps 60 -s res://tests/progression_test.gd
godot --headless --fixed-fps 60 -s res://tests/strategy_test.gd
godot --headless -s res://tests/inventory_test.gd
godot --headless --fixed-fps 60 -s res://tests/equipment_ui_test.gd
godot --headless -s res://tests/combat_test.gd -- --balance
godot --headless -s res://tests/campaign_test.gd -- --balance
godot --headless --fixed-fps 60 -s res://tests/ui_test.gd
godot --headless --export-pack Desktop ../Ironbound.pck
```

The balance runs simulate 240 battles and 48 campaigns. The UI test uses a separate save and sends clicks to the regions drawn by the live game. The launcher uses the pack when current and falls back to the project when you edit the source.

To check that all 212 designs affect both the large illustration and the battle miniature, run `godot --script res://tests/figure_test.gd` in a graphical session.

To build the browser game, install the Godot 4.8 Web export templates, create `../build/web/` and run `godot --headless --export-release Web ../build/web/index.html`. Serve that directory over HTTP. The published build uses the single-threaded Web preset and includes the [Godot license](https://hrafnir.github.io/Ironbound/GODOT-LICENSE.txt) and [third-party notices](https://hrafnir.github.io/Ironbound/GODOT-COPYRIGHT.txt).

The [Source Sans 3 and Source Serif 4 fonts](fonts/FONT-SOURCES.txt) are distributed under the SIL Open Font License. The original license texts are in [fonts](fonts/). When publishing, include the Godot notices and font licenses beside the build. The sharing preview uses a screenshot of the campaign map named `preview.png`.
