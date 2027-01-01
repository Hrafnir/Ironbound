# Ironbound

A grain cart returns to Stoneford with a child’s mitten nailed to its bed. The driver swears he carried only rye. Runa wants to know what happened to her brother.

Lead the Grey Wolves in a single-player mercenary RPG made in Godot 4.8. Choose who to trust, keep your fighters paid and command them in turn-based battles. While you follow the trail, armies lay siege to cities and caravans risk the roads.

**Version 0.12.0 · Diplomatic Missions** lets the Wolves broker peace, provoke a war or break an alliance. Press **N** on the map for missions, **P** for treaties, **R** for faction service, **K** for war contracts or **J** for quests.

[**Play Ironbound in your browser**](https://hrafnir.github.io/Ironbound/) · [Download the game](https://github.com/Hrafnir/Ironbound/releases/latest)

![The Grey Wolves on the expanded world map with six provinces, cities, frontier posts and moving parties](screenshots/World.png)

## Play

**[Play online](https://hrafnir.github.io/Ironbound/)** in a desktop browser with WebGL 2 and a mouse. Each player has a separate campaign in their browser profile. Clearing site data or playing in private mode can erase progress. Desktop and browser saves are separate.

**Offline browser** — Extract the entire [browser ZIP](https://github.com/Hrafnir/Ironbound/releases/download/v0.12.0/Ironbound-0.12.0-Browser.zip) and open **Play Ironbound.html**. Keep the assets folder beside it. Support for local files varies by browser.

**Godot desktop** — Import **project.godot** into Godot 4.8 and press **F5**. You can also download **Ironbound.pck** from Releases and run `godot --main-pack Ironbound.pck` using Godot 4.8.

## Quick start

1. In **Stoneford**, choose **Take contract** to review **Bridge Watch**. Pick **Fight without an oath** for your first battle. Optional oaths offer more pay and loot, but breaking one costs morale even if you win.
2. Use **Swap positions** before your first order. Keep Runa behind your front line. Her long shot reaches six hexes. Leif can thrust over an ally with his spear.
3. Select a mercenary and click a teal hex to move. Hover over an enemy to preview accuracy and damage. A red outline marks a legal attack. Each fighter has separate action points, so you can switch between them before ending the turn.
4. After victory, check the spoils and click any portrait with a gold star to spend training or talent points. The millers send 14 rations for the road. Camp if wounded and check your supplies at **Trade**.
5. Press **J** on the map. In **Quests**, choose **Show on map** to find **Ashfield**. Review the journey and press **March to Ashfield** when ready. On arrival, press **J** again and choose how to help the carter.

## Diplomatic missions

Press **N** on the map, or press **P**, select a pair of banners and choose **Missions**. The current treaty determines your options. Preview both stops before committing. You can accept from anywhere and carry **one diplomatic mission at a time**, alongside your war contracts and cargo.

![Diplomatic missions showing the two stops, available choices and treaty consequences](screenshots/Missions.png)

1. Choose **Accept mission** to start the clock. Both stops share a deadline of **at least 96 hours**. Longer journeys allow normal marching time plus at least twelve hours. The councils keep meeting and a change in the agreement can end your mission early.
2. Choose **Show on map** to locate the first stop. Check the arrival time, choose a pace and order the march. The sealed letter marks your current destination.
3. On arrival, press **N** and pick one of two actions. Check the costs and effects before choosing. Follow the letter to the second stop and make your final choice **before** the deadline.

| Mission | First stop | Second stop | Result |
| --- | --- | --- | --- |
| Broker peace between enemies | Spend 6 rations or 30 gold to escort prisoners. | Post a 35-gold bond or offer hostages at a cost of 8 morale. | Peace, 8 renown and +1 standing with each faction. |
| Provoke a war between peaceful factions | Spend 30 gold on evidence or recruit false witnesses for 5 rations and 4 morale. | Decide which side declares war. | 50 gold, +1 standing with the attacker and −2 with the other side. |
| Break an alliance | Bribe a clerk for 30 gold or steal the deed for 5 morale. | Testify for +1 standing with the second faction and −1 with the first, or pay 40 gold to stay anonymous. | 65 gold. The alliance ends and the factions remain at peace. |

**Try The Price of Grain on day one.** In Stoneford, choose the Crown and the Commons. Accept the mission and **Feed the prisoners**. Choose **Show on map**, march to **White Pools**, then press **N** and **Post a bond**. Bring 6 rations and 35 gold in addition to your travel costs.

Meeting places are fixed when you accept, even if the garrison changes. A peace mission can lift a siege, a declaration of war can pull in an ally, and breaking an alliance can cost you hired support. Check **P** for the new terms and **K** for orders you can still fulfill.

![A completed prisoner exchange lifts the siege of Stoneford](screenshots/Peace.png)

## Shifting Banners

Press **P** on the map or open **Diplomacy** from **Factions** or the **War room**. Select a pair of banners to see the current terms, what led to them and the earliest review date. The **Council record** lists recent decisions. The Wolves’ own standing determines who is hostile while you’re independent.

![Diplomacy showing a pair of banners, the terms between them and recent council decisions](screenshots/Diplomacy.png)

The Crown, the Commons and the Church begin at war. Their councils meet after **72 hours** and then once a day. A diplomatic mission can change the terms before a council meets. Losses, besieged towns, depleted treasuries and threats on a second front can push rulers toward peace. A common enemy can bring them into an alliance. A claim on a lost city can bring them back to war.

| Relationship | Earliest council review | What it means while serving one side |
| --- | --- | --- |
| War | After 3 days | The other faction is an enemy. Its patrols can intercept you. You can attack its troops and earn victory pay. |
| Peace | After 2 days | Trade and protect its caravans from bandits. You can’t attack it, join its wars or hire its mercenary companies. |
| Alliance | After 5 days | Take military orders from either ally, reinforce their towns and hire their mercenaries. The allies share a common front. |

**A review can leave the agreement in place.** Peace ends battles and sieges between the two factions. Allies enter wars and make peace together. If their alliance breaks up, they return to peace before they can fight each other.

Check **K** after a council. If your employer’s ally becomes neutral, a signed siege relief order from that faction is released, but a bandit hunt can stay open. If the two factions go to war, you lose the hunt too. If a treaty forbids an attack you’re marching toward, the Wolves halt. Your daily pay and end date stay the same even if your employer is at peace with everyone.

## Under Contract

Press **R** or click **Factions** on the map. You can also click a banner in the **War room**. Pick one employer and a term, review the pay and any orders you’ll give up, then choose **Seal contract**. A messenger carries your answer from anywhere on the map.

![Comparing faction standing, service terms and daily pay](screenshots/Factions.png)

| Term | Standing required | Daily pay |
| --- | --- | --- |
| 7 days | Neutral or better | 10 gold + standing |
| 14 days | +1 or better | 13 gold + standing |
| 28 days | +2 or better | 16 gold + standing |

The rate is fixed when you sign. At +2 standing, a 14-day term pays 15 gold a day. Your employer pays every **24 hours** through the end of the term. If you sign at noon, your first payment arrives at noon tomorrow. Keep enough gold for tonight’s wages.

Each field victory over a faction at war with your employer pays **25 extra gold**. Finish the term with at least one such victory to gain one point of standing with your employer. A victory over bandits can earn a bounty but doesn’t count toward that bonus. Choosing **Break contract** costs two points of standing and eight morale, and you must wait 72 hours to sign another retainer.

### Friends and enemies

Standing ranges from **−3 to +3**. At −2 or below, a faction is hostile even when you’re independent. At −1 you can trade but can’t enlist. While independent, choose **Make amends** to restore neutral standing for 45 gold per missing point.

* During service, your employer’s treaties determine who you may attack or aid. You keep your standing, but lose positive bonuses with current enemies. When you sign or a treaty changes, the company releases incompatible war contracts and hired support.
* Enemy towns refuse recruits, equipment trading and smithing. A bundle of 18 rations costs 12 extra gold. You can’t aid enemy troops, take their war contracts or buy services and new pacts at their posts. You can still release a pact and follow **The Winter Tithe**.
* Enemy armies and mercenaries can intercept you outside settlements. Fight or choose **Slip away** to spend four morale and avoid enemy patrols for 12 hours. You need at least five morale to slip away. Bandits can still intercept your march.

## War contracts

Press **K** on the map, click **Contracts** above it or open **Quests** with **J** and select **War contracts**. The clock pauses while you read. The board starts empty. As the war unfolds, factions post offers in response to events on the roads and at the gates.

![The War contracts board showing the employer, objective, reward and time remaining](screenshots/Contracts.png)

Select an offer and choose **Accept contract**. You can sign several at once, even on the march. Signed orders appear first, then the nearest offers. **Show on map** locates the target. Click a quill on the map to reopen its contract. Gold marks an open offer and green marks a signed one.

| Contract | How to earn it | Time available | Pay |
| --- | --- | --- | --- |
| Bandit hunt | Defeat the named band threatening a caravan. Intercept it, fight against it in a clash or win an **Auto** skirmish. | Up to 72 hours | 65 gold and 3 renown |
| Siege relief | Fight for the defenders and lift the siege, or defeat the besieging army in a clash outside the walls. | While that siege lasts | 105 gold and 5 renown |
| Provisions | Bring 18 of your own rations to the requested city or frontier post. Reopen the signed order there and choose **Deliver 18 rations** to hand them over. | Up to 120 hours | 125 gold and 4 renown |

**Deadlines run from the hour an offer appears.** Signing later gives you less time. Act before the displayed hour. A contract can close early if the band scatters, a siege ends or the front shifts. A peace treaty can end a siege before you reach it. A hunt can outlast the caravan fight. If you’ll miss that clash, **Track** follows the band at normal pace in case it survives.

For a hunt or siege, **Review battle** opens the briefing with the matching side selected. You can also open **Battles**, pick a side and choose **Accept contract** directly in the briefing. **Sign before deployment.** The victory total will include the bonus.

A field victory can pay one war contract bonus alongside your usual rewards and any service bonus. For example, lifting a siege for your employer can earn 105 gold for the signed relief order and 25 gold for defeating a rival. Completing an order can also earn one point of standing with the employer. Fighting for the other side, retreating or losing earns no bonus. Use **Release contract** to give up a signed order.

A faction may request **Provisions** after losing a city or suffering a rout. Delivering reinforces the garrison and replenishes its stores. A faction in exile can direct you to a loyal post, where the shipment funds its treasury and strengthens a nearby company. Keep extra food for your mercenaries. These requests leave your regular cargo slot free.

### Try a bounty on day one

1. In a fresh campaign, press **Space** in Stoneford before taking Bridge Watch. After one hour, the clock pauses as the **Royal Grain Train** and **The Ragged Sons** clash nearby.
2. Press **K**, select **Hunt The Ragged Sons**, then choose **Accept contract** and **Review battle**.
3. Check that the briefing includes the signed bonus. Choose **Fight for Royal Grain Train**. Protect the wagonmaster for five rounds or defeat the attackers to earn the bounty. If independent, you can instead raid the caravan, forfeiting the bounty for that battle.

![Choosing whether to protect the grain caravan or join the raiders](screenshots/ChooseSide.png)

## The Winter Tithe

The four-act campaign introduced in 0.8.0 spans nine story objectives. From Stoneford, ride west into the grain country of **The Westroad**, north into **Pine Moor**, then east across **Frostmarch**. At Mossgate, you’ll have to choose which lead to pursue. Your decision changes the battle you fight and how your company approaches Wolfscar.

Open **Quests** and select an entry on the left to see its location, objective and rewards. **Show on map** centers the destination so you can plan the march. Once there, reopen the entry to make a decision or choose **Begin battle**. **Story so far** recalls your decisions. When a local shipment is going the same way, **Take cargo** posts the bond and selects the destination. Check the deadline before you march.

![The Winter Tithe quest journal showing the current objective and where to find it](screenshots/quests.png)

Six side quests become available during the investigation. Some offer supplies or standing. Others give the Wolves an advantage at the final siege. Finish any you want to pursue **before freeing the prisoners**. Following the evidence unlocks the fight with the Jarl. There is no renown requirement.

### Which jobs can you repeat?

* **Town contracts** pay once per campaign. Iron Crag, Brookstead, Grey Abbey and Brinehaven each offer a second job once you’ve won their first and secured Stoneford bridge. Stoneford’s second contract opens after you recover the ledger in the west. A change of ruler never resets the board.
* **Quest battles and regular cargo deliveries** also pay once. You can try an unfinished fight again if the company survives. An overdue cargo delivery costs you the bond, but you can take it again after the waiting period.
* **Diplomatic missions** reopen after seven days for each pair affected by a successful mission. If you abandon a mission, miss its deadline or a council decision ends it early, that pair waits 48 hours before accepting another mission. Costs already paid are lost. If an ally must join the talks, its waiting period applies too.
* **War contracts** pay once for each incident. A new siege, caravan attack or shortage can generate new work, even where you’ve finished every town contract.
* **Field battles** follow the war. You can still join clashes, attack moving parties and fight in sieges after clearing a town’s contracts. Only the story siege can free the prisoners at Wolfscar.
* After defeating the Jarl and his guard, choose **Keep playing** to equip your spoils, pursue missing relics and take two final, one-time patrols at Wolfscar. The company still needs pay and food.

## Save, load and retry

Ironbound resumes your **Autosave** on launch. It records your quest choices, completed jobs, route, chosen side, war, hired support, oath and tactical battle, even during an allied or enemy turn. Treaties, council decisions, diplomatic mission progress, open offers, signatures, standing, service pay, deadlines and the wait after breaking a contract survive a reload. Loading a save restores the campaign clock at the saved hour.

* **Shift + S** opens **Save game** from the map or an active battle. Pick one of six manual slots. Empty slots save immediately. Replacing an occupied slot requires confirmation. Finish any open event or battle report before saving.
* **Shift + L** opens **Load game**. Check the day, location or battle round, then confirm your choice. Loading a manual save or checkpoint replaces the autosave. Starting a new campaign also replaces the autosave. Your six manual saves stay intact.
* **Retry battle** is available in the battle menu and on a defeat or retreat report. Confirm to undo the attempt and return to deployment before the first turn. Your chosen side or oath stays the same. To change that choice, load a save made before deployment.

![Load game with the autosave, battle start and six manual slots](screenshots/LoadGame.png)

**Battle start** holds one deployment at a time. Starting another fight replaces it. A manual save made during a battle also carries that fight’s own retry point. A battle begun before version 0.7.0 has no deployment checkpoint.

On desktop, the autosave is `user://ironbound.save`. The checkpoint adds `.battle` and manual saves add `.slot1` through `.slot6`. On macOS these files are under `~/Library/Application Support/Godot/app_userdata/Ironbound/`. If the browser warns that storage is unavailable, saves may last only until you close the game.

### Continuing an older campaign

**Saves from 0.11.0** keep the existing treaties, council record, retainer, signed orders and any battle in progress. You start with no diplomatic mission underway.

**Saves from 0.10.0** keep your employer, pay, signed orders and any battle in progress. When upgrading from 0.10.0 or earlier, all three factions begin at war. Their first council review comes 72 game hours after the saved hour. Future loads keep the council schedule. Back up a save first if you plan to return to an older version.

**Saves from 0.9.0** keep your standing, signed war contracts, deadlines and campaign progress. You start independent and can sign your first retainer from the map.

**Saves from 0.8.0 are compatible.** Your journey, story decisions, war and any battle in progress carry over. The board opens with offers based on current events and no signed orders. A battle already underway earns its ordinary rewards.

**Saves from 0.5.0 through 0.7.0** also keep your journey, the existing war and any battle in progress. Loading adds the frontier posts and parties introduced with The Winter Tithe.

* The story starts at **Stoneford**, or **Ashfield** if you already won Bridge Watch. An ongoing final siege resumes at Wolfscar. A company that already freed the prisoners keeps its victory. Start a new campaign to play the story from the beginning.
* Previous contract victories count toward each town’s limit. You can finish a contract battle already in progress, even if it was a repeat under the old rules.
* Cargo in transit keeps its deadline. Older saves recorded when you took a delivery but didn’t distinguish success from expiry. Previously attempted routes with no active cargo count as complete.

**Upgrading from 0.4.0 or earlier?** The war begins at midnight on your current campaign day. Your company resumes at its last town or frontier post with equipment, injuries, training, pacts, cargo and unfinished battles intact. Veterans from before the training system receive unspent points and a choice of memory.

## Your mercenaries

Click a portrait beneath the map. A gold star means that fighter has a choice to make. When signing a town contract with **The Champion** oath, click a portrait to name the fighter who must survive and score a kill.

* **Training** begins with two points. Spend them on Might, Vigor, Finesse, Agility or Nerve. Each recruit also has a personal memory with two permanent outcomes. Runa can learn to read the wind for accuracy or wait for a clear shot for better critical hits.
* **Talents** unlock when you earn your first level. Each level up to 12 grants one talent point and one attribute point. The six core talents are available to every weapon family.
* **Disciplines** branch from Parry, Lightfoot, Hawkeye and Battle Cry. At level 3, take the first node in Warden, Raider, Hunter or Captain. At level 4, pick one branch of that discipline once the matching attribute reaches rank 2. For instance, a Hunter with Long Reach may choose extra damage from elevation or hamper an enemy’s next turn with a special hit.
* **Weapon mastery** records up to three hits per victory with each weapon family. At 4, 10 and 18 marks, that fighter gains +2 accuracy, +3% critical chance and +1 damage respectively while using that family. Switch weapons freely without losing practice.

![Runa choosing a memory](screenshots/Training.png)

## Marching across the realm

The Winter Tithe added 24 frontier posts and expanded the map to four times its original area. The Valley, Highlands and Tidelands occupy the southeast. The Westroad lies to the southwest, Pine Moor to the northwest and Frostmarch to the northeast. There are **40 destinations** across six provinces.

Select a town or post, choose a pace and check the arrival time and costs before you march. **Click open ground** to march immediately to a point on land. Rivers are slower to cross away from bridges, and rough country takes longer to traverse.

Drag to pan, scroll to zoom and click the percentage between **−** and **+** to see the entire realm. Select a site in this overview to zoom in. Press **F** to follow your company again.

**Space** pauses or resumes the clock. **1×**, **2×** and **4×** set the speed. You can let an hour pass while standing still, pause to study an approaching army or change destination halfway through a march. **Right-click** to halt and cancel the route. Pausing preserves it.

| Pace | Speed, costs and recovery |
| --- | --- |
| March | Normal speed. A full day with food restores up to 4 health per mercenary. |
| Escort | Pay 8 gold up front per 24 hours of the route, rounded up. Travel a little slower, improve your skirmish odds and slip past bandits for free. |
| Forced | March 40% faster. A full day at this pace uses half the usual rations, rounded up, and gives no travel healing. Mixed days account for the hours spent marching hard. |

At midnight, pay wages and feed the company. A normal day costs one ration per mercenary. The four starting Wolves need 21 gold and four rations a day. A missed payroll or food shortage costs 15 morale each. If morale reaches zero or the last mercenary dies, the company disbands. **Camping, town contracts and quest battles each advance the war by a full day.**

### Pacts, supplies and deliveries

Each of the **34 frontier posts** awards two renown on your first visit. You can hold **three pacts** and carry one battle preparation at a time. A pact lasts until you return to that post to release it. Ordinary services become available again after four days.

* At **Ashfield**, 10 gold buys 24 rations. Rebuilding the barn costs 36 gold and returns up to four gold and one ration each day. Keep enough to pay the full bill at midnight. Pact reimbursements arrive after the company eats and collects wages.
* The **Crow Tower** pact forces bandits and enemy patrols to get 20 steps closer before they can intercept you. **Saint’s Rest** restores one health per round in battle. **Stag Hollow** improves bow accuracy and critical chance.
* At **The Weighhouse**, put down a 12-gold bond and haul grain to **Mossgate** in four days for 180 gold. Carry bedding from **Hollow Oak** or mail from **Rookery** to **The Refuge** for both gold and rations.

There are **11 regular cargo routes**. Carry one load at a time. Click the cargo notice to select the destination and arrive by the listed day to collect the payout, which includes your bond. Check the deadline before camping or fighting.

## Fighting on the world map

| Order | How to start | Reach |
| --- | --- | --- |
| Attack a party | Select a banner and choose **Attack bandits**, **Attack army**, **Attack company** or **Raid caravan**. Review the target and press **Fight battle**. | 95 steps from the target |
| Join a clash | Open **Battles** or click the crossed swords on the map. Select a side your contract allows, then press **Fight for** the company you chose. | 140 steps from either party |
| Join a siege | Select a besieged city and click **Join siege**, or select the siege in **Battles**. Choose the defenders or attackers. | 140 steps from the city |

**Battles** lists active fights by distance, with hours left for clashes and progress for sieges. While you wait in place, a new fight within reach pauses the clock. If you are too far away, **Intercept party**, **March to battle** or **March to siege** starts a forced march. Time passes on the road. A moving party can get away and a siege can end before you arrive. When you get within reach the clock pauses so you can confirm, change sides or back out.

**Gold rings mark allies.** Hover over a fighter to check their health and gear. Only the Grey Wolves take your orders or swap positions. When you end your turn, allied troops act on their own before the enemy.

### At the gates

The gold hex marks the gate. Stone walls block movement and shots. The battlements on either side offer high ground.

* **Attackers** win by occupying the gate through the enemy turn or defeating the garrison. A win hands the city to the attacking faction.
* **Defenders** can lift the siege by eliminating the attackers or holding out for six rounds. If the enemy takes the gate, retake it on your next turn or lose the city.
* At **Wolfscar**, the outer walls can fall, but only the campaign contract can free the prisoners.

![The Grey Wolves and allied troops fighting over the gate between stone battlements](screenshots/Gate.png)

### Pay and consequences

Fighting stops your march. Each tactical field battle advances the war by **three hours**, even if you retreat. Wages and rations come due only if those hours cross midnight. A victory pays gold and grants local gear and experience. Retreat costs seven morale and leaves wounds in place.

You can lose one point of standing with the opposing faction even if you retreat or lose. A victory can earn one point with the faction you helped. If you withdraw, the surviving forces can continue fighting.

**Raiding a caravan costs five morale whatever the outcome.** That penalty stacks with the cost of retreat or defeat. Kill the wagonmaster by the end of round seven to win gold, gear and 12 rations. A raid earns no renown.

## The war room

Press **G** to check the front. When the latest dispatch appears below the map, you can also click it. The Crown wears red, the Commons blue and the Church gold. Each banner shows the faction’s treasury and holdings. Select one of the six city rows to locate it on the map. Use **Older** and **Newer** to read six dispatches at a time.

![The war room showing faction treasuries, garrisons, supplies, sieges and dispatches](screenshots/WarRoom.png)

The war involves **38 moving parties**. Armies muster and lay siege, caravans supply garrisons and bandits raid the roads. A starving city falls faster. A faction that loses its last city can regroup at a frontier post and return. Across the new provinces, rival patrols occupy posts and local trade funds the warring factions.

At a city, choose **Fortify** to spend 32 gold on reinforcements and supplies. During a siege, this also pushes the attackers back. **Aid siege** costs 36 gold and strengthens the attackers instead. Helping one side can cost standing with the other. Winning a town contract reinforces the owner if you can give it military aid. During service, only your employer and its allies qualify.

**Meet a party on the road.** Select its banner to see its strength and destination. Choose **Follow** to get within 70 steps for trade, hiring or a quick skirmish. Parties already fighting offer a chance to join the battle. Roadside actions have a 24-hour wait per party. The two city aid orders share a separate 24-hour wait in each city.

| Party | Your options |
| --- | --- |
| Field army | Give six rations to reinforce its ranks and gain standing with its faction. |
| Caravan | Buy 12 rations for 13 gold, sell eight for seven gold or pay the surgeon 18 gold to heal up to 14 health per mercenary. |
| Mercenary company | Pay for a city attack or defense, or send frontier mercenaries to patrol or occupy a local post. Hire support for +5 accuracy and +3 defense in your next tactical battle. Attacking that company forfeits its support. |
| Bandits | Choose **Auto · Drive off** for renown, **Auto · Rob camp** for gold or **Slip away** for safe passage. The odds reflect both sides’ strength, including your gear and wounds. An automatic loss costs health and morale. |

Bandits can intercept a march. The clock pauses while you choose a response. **Attack bandits** opens a tactical battle where killing the chief scatters the camp. **Auto** resolves the skirmish immediately and leaves hired battle support available. Slipping away normally costs one ration per mercenary, or morale if you lack provisions.

Each positive point with the local ruler cuts a recruit’s price by five gold. Crown standing affects equipment and smithing prices, the Commons influence ration prices and the Church affects healing in camp. Negative standing makes these terms worse. The chronicle records your relationships and the oaths you’ve kept or broken.

## The quartermaster

Press **I** between battles. Every mercenary can wear 16 separate pieces. Store a weapon, shield or coat on one person and it belongs to them until you move it. The stash is shared. Armor layers, weapons and accessories all contribute to combat. Your company starts with nine spare pieces. Try putting the Watch Mantle and Watch Kit on one mercenary for the Stoneford bonus.

**Try on** previews a piece on the selected mercenary before you commit. Click the figure or press **V** for a head-to-toe view. On your turn in battle, use **Inspect** to examine the selected fighter without spending action points. The same 16 layers are drawn on the field, where small details like rings are harder to see.

![Runa with a shortbow and a weathered kettle helmet](screenshots/Runa.png)

![Company equipment and regional sets](screenshots/Inventory.png)

* **Stash** lets you pick an item and see the resulting stats on the left. Green and red numbers show the change. **Compare all** previews the same item on the entire company. Double-click to equip or remove an item. You can also drag it to a portrait, its matching slot or the stash. Selling requires confirmation.
* **Company** lists equipment other mercenaries are wearing. Select the recipient above, then the item to transfer. You can inspect the cost to its previous wearer. Displaced pieces return to the stash. A fallen mercenary’s gear is recovered.
* **Merchant** offers 12 pieces per day, including local specialties. You can buy directly into an empty or occupied slot or reserve an item for later. **Forge** improves an equipped weapon or chest piece by two damage or five armor per tier, up to tier three. The improvement travels with the item.
* **Collection** records 200 equipment designs and 12 relics separately from their quality rolls. Stars mark discoveries, which stay recorded after a sale. Use **Missing** to plan your next trip. Search with **F** by name, town, set, stat, slot, quality or wearer. Click an empty slot to narrow the list. Use the mouse wheel or arrow keys to page through it.

Each victory brings two to four pieces. A kept oath adds a local reward. More difficult contracts improve the odds of finding a relic. **Loot** shows the latest battle’s unassigned spoils. Each of the six towns has two relics. When possible, finding a duplicate first awards its undiscovered local counterpart.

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

## Orders

![The Grey Wolves at Bridge Watch](screenshots/Battle.png)

| Control | Action |
| --- | --- |
| Left click | Select, move, attack or confirm an order |
| Right click | Halt a march, cancel a special attack or close a panel |
| Drag / WASD / arrow keys | Pan the map |
| Mouse wheel / + / − | Zoom the map |
| F / Home | Find and follow the company on the map |
| Battles | List active clashes and sieges and choose a side |
| N | Review diplomatic missions, locate your next stop or choose an action there |
| P | Open Diplomacy, compare treaties and read the council record |
| R | Open Factions, compare terms, sign or break a retainer, or make amends |
| K | Open War contracts on the map, review signed orders or deliver provisions |
| J | Open Quests, locate a lead or follow the War contracts link |
| G | Open the war room and read dispatches |
| I | Open or close inventory between battles |
| V | Inspect a mercenary in inventory or on your turn in battle |
| 1–6 | Choose a mercenary on the map, in inventory or in battle |
| Tab | Cycle through mercenaries who still have AP |
| Q / W / E | Basic attack, weapon skill, guard |
| Space | Pause or resume the map clock, or end your turn in battle |
| Shift + S / Shift + L | Open Save game / Load game |
| H / M | Contextual help, toggle sound |
| Esc / F11 | Menu or back, toggle fullscreen |

Basic attacks cost 3 AP, skills 4 AP except the belt knife’s 2 AP Quick thrust, and Guard 2 AP. An uphill step or a step into mud usually costs 3 AP. Leaving an adjacent enemy costs 1 extra AP. High ground grants +10 accuracy against lower targets. In melee an adjacent ally can help you flank, adding 12 accuracy and 3 damage. Guard reduces incoming accuracy and damage, and a missed melee attack can draw a counterstrike.

Armor is repaired after battle. A first fall leaves a permanent scar and reduces maximum health by 4. A second fall is fatal. The dead stay in the company records and cannot be recruited again.

## Project notes

The campaign spans six provinces, six towns and 34 frontier posts. It includes 11 town contracts, two postgame patrols, six side quests and 11 regular delivery routes. The war generates three kinds of contract and nine diplomatic missions across the three pairs of factions. Each faction offers three service terms. Eight mercenaries can join the company.

The art direction and built-in Imagegen prompts are in [art/prompts.md](art/prompts.md). Original instrumental music and effects were created with Sound and mixed for the game. Runtime audio is in [audio](audio/).

From this folder, with Godot 4.8 on the command line, run the following to import, test and build a desktop resource pack.

```sh
godot --headless --import
godot --headless -s res://tests/catalog_test.gd
godot --headless --fixed-fps 60 -s res://tests/progression_test.gd
godot --headless -s res://tests/war_test.gd
godot --headless -s res://tests/writs_test.gd
godot --headless -s res://tests/war_contracts_test.gd
godot --headless --fixed-fps 60 -s res://tests/war_contracts_ui_test.gd
godot --headless -s res://tests/envoy_test.gd
godot --headless --fixed-fps 60 -s res://tests/envoy_ui_test.gd
godot --headless --fixed-fps 60 -s res://tests/envoy_map_test.gd
godot --headless -s res://tests/diplomacy_test.gd
godot --headless -s res://tests/diplomatic_war_test.gd
godot --headless -s res://tests/diplomacy_service_test.gd
godot --headless --fixed-fps 60 -s res://tests/diplomacy_ui_test.gd
godot --headless -s res://tests/service_test.gd
godot --headless --fixed-fps 60 -s res://tests/service_ui_test.gd
godot --headless -s res://tests/enemy_patrol_test.gd
godot --headless -s res://tests/encounters_test.gd
godot --headless -s res://tests/intervention_test.gd
godot --headless -s res://tests/field_combat_test.gd
godot --headless -s res://tests/field_campaign_test.gd
godot --headless --fixed-fps 60 -s res://tests/field_ui_test.gd
godot --headless --fixed-fps 60 -s res://tests/save_slots_test.gd
godot --headless -s res://tests/migration_test.gd
godot --headless -s res://tests/march_test.gd
godot --headless --fixed-fps 60 -s res://tests/strategy_test.gd
godot --headless --fixed-fps 60 -s res://tests/winter_test.gd
godot --headless --fixed-fps 60 -s res://tests/quest_ui_test.gd
godot --headless --fixed-fps 60 -s res://tests/overland_test.gd
godot --headless -s res://tests/inventory_test.gd
godot --headless --fixed-fps 60 -s res://tests/equipment_ui_test.gd
godot --headless -s res://tests/combat_test.gd -- --balance
godot --headless -s res://tests/campaign_test.gd -- --balance
godot --headless --fixed-fps 60 -s res://tests/ui_test.gd
godot --headless --export-pack Desktop ../Ironbound.pck
```

The war test simulates four 30-day campaigns. Append `-- --long` to run 24. The march test covers 4,680 routes, pursuit, payroll and saves in transit. The encounter test covers trade, reinforcements, ambushes and hired support. The overland test exercises mouse and keyboard controls, intercepting a caravan and reloading a pursuit. The strategy test exercises all 34 posts, delivery limits, payroll, tactical bonuses and map controls. The winter test covers the campaign story.

The writs test follows incidents from posting to closure and checks expiry and recovery. The war contracts test covers signed and unsigned orders, both sides of a battle, supply handovers, duplicate payouts and migration from 0.8.0 saves. The war contracts UI test uses the map, quest journal, notice board and briefing, then checks that signed orders survive a battle reload.

The envoy test follows a two-stop journey and checks all 36 decision paths across nine missions, including treaty changes, costs, standing, time limits, repeat attempts and upgrades from 0.11.0 saves. The mission UI and map tests cover the journal, destination markers, travel, arrival and deadline warnings.

The diplomacy tests cover council decisions, alliances and changes on the front. The diplomacy UI test follows treaties through the map, war room and service panel. The diplomacy service test checks which battles, orders, trades and hires remain available when treaties change during service. It also resumes a siege from 0.9.0 and 0.10.0 saves.

The service test checks all three terms, midnight payroll, allegiance, trade restrictions, reparations, 0.9.0 saves and a siege relief victory after reloading mid-battle. The service UI test checks signing, departure, cooldowns and amends. The enemy patrol test covers pursuit, interception and safe passage.

The intervention test checks how casualties, retreats and victories change the war. The field combat test covers allied turns, objectives and both sides of clashes and sieges. The field campaign test checks rewards, injuries, midnight payroll and archived 0.5 saves when available. The field UI test clicks through attacks, ambushes, side selection, pursuit, reloads and battles that end before arrival.

The save slot test checks all six slots, overwrite confirmation, cancellation, autosaving, battle restarts and recovery from unreadable saves. The migration test creates sample saves, continues unfinished battles and checks that malformed saves leave the running campaign intact. It also reads historical fixtures if present. Append `-- --generated-only` to skip those files.

The balance runs simulate 240 battles and 48 campaigns. The UI test uses a separate save and sends clicks to the regions drawn by the live game.

To check that all 212 designs affect both the large illustration and the battle miniature, run `godot --script res://tests/figure_test.gd` in a graphical session.

To build the browser game, install the Godot 4.8 Web export templates, create `../build/web/` and run `godot --headless --export-release Web ../build/web/index.html`. Serve that directory over HTTP. The published build uses the single-threaded Web preset and includes the [Godot license](https://hrafnir.github.io/Ironbound/GODOT-LICENSE.txt) and [third-party notices](https://hrafnir.github.io/Ironbound/GODOT-COPYRIGHT.txt).

The [Source Sans 3 and Source Serif 4 fonts](fonts/FONT-SOURCES.txt) are distributed under the SIL Open Font License. The original license texts are in [fonts](fonts/). When publishing, include the Godot notices and font licenses beside the build. The sharing preview uses a screenshot of the campaign map named `preview.png`.
