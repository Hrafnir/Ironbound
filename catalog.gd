extends RefCounted
## Equipment found along the road to Wolfscar. Only the campaign assigns IDs.
## Every call returns fresh dictionaries. None of these rolls uses the combat RNG.

const SLOTS := [
	"main", "off", "head", "shoulders", "cloak", "neck", "body", "under",
	"arms", "hands", "belt", "legs", "feet", "ring", "charm", "pouch"
]
const WEAPONS := ["sword", "axe", "spear", "bow"]

# Stable base_id = row. Append new patterns to preserve existing saves.
# Name, slot, gold, stats, provenance, icon, region (-1 for common stock), minimum rarity.
# A weapon's reach, base damage and special move come from Combat.WEAPONS.
const GEAR := [
	# Standard patterns · 0
	["Watch Sword", "main", 24, {"weight":3}, "A number on the guard once matched a peg in the Stoneford armory.", 0, -1, 0],
	["Longsword", "main", 55, {"weight":4, "power":2, "defense":-2}, "The long blade cuts deep but takes a moment to bring back on guard.", 1, -1, 0],
	["Broad Axe", "main", 24, {"weight":6}, "Pitch blackens the haft. Shipwrights use the same iron to square a keel.", 2, -1, 0],
	["Bearded Axe", "main", 61, {"weight":8, "power":3, "skill":-4}, "A smith at the Crag forged the beard long enough to hook a shield.", 3, -1, 0],
	["Ash Spear", "main", 21, {"weight":3}, "A leather thong marks where the rear hand should grip the ash.", 4, -1, 0],
	["Boar Spear", "main", 49, {"weight":5, "power":1, "piercing":9, "defense":-1}, "The lord's hunt ended years ago. His foresters still carry the spears.", 5, -1, 0],
	["Shortbow", "main", 23, {"weight":2}, "Small enough to draw from a thicket without stirring the branches.", 6, -1, 0],
	["Yew Longbow", "main", 57, {"weight":4, "power":2, "skill":-3}, "The stave bears a row of little cuts, one for each winter it seasoned.", 7, -1, 0],
	["Linden Shield", "off", 27, {"weight":3, "armor":4}, "Linden boards stretch under the axe. A split plank is easy to replace.", 8, -1, 0],
	["Kite Shield", "off", 59, {"weight":6, "armor":7, "defense":4, "skill":-4}, "A strip of iron guards the knee. It drags on the arm after a long march.", 9, -1, 0],
	["Quiver", "off", 15, {"weight":1, "armor":1}, "Thick hide keeps the points off the archer's back.", 10, -1, 0],
	["Bodkin Quiver", "off", 43, {"weight":2, "piercing":12, "skill":-2}, "The fletchers of Brookstead bind these narrow points with red thread.", 11, -1, 0],
	["Hide Cap", "head", 13, {"weight":1, "armor":2}, "A second layer of oxhide covers the crown.", 12, -1, 0],
	["Nasal Helm", "head", 22, {"weight":2, "armor":3}, "The battered nose guard has been straightened more than once.", 13, -1, 0],
	["Great Helm", "head", 48, {"weight":5, "armor":8, "skill":-4}, "The slit lets in a finger of daylight and little else.", 14, -1, 0],
	["Hide Mantle", "shoulders", 28, {"weight":2, "armor":2, "defense":1}, "Overlapping strips hide the gap beneath a raised arm.", 15, -1, 0],
	["Pauldrons", "shoulders", 53, {"weight":4, "armor":6, "skill":-2}, "Steel ridges turn a cut aside before it reaches the neck.", 16, -1, 0],
	["Wolf Pelt", "shoulders", 41, {"weight":2, "armor":1, "morale":7}, "The last trapper in the pass trades his furs for salt and lamp oil.", 17, -1, 0],
	["Green Hood", "cloak", 30, {"weight":1, "skill":3}, "Cut close at the cheeks so the edge never catches a bowstring.", 18, -1, 0],
	["Red Cape", "cloak", 35, {"weight":1, "morale":9, "defense":-1}, "A rallying point in the press of battle, and a fine target for archers.", 19, -1, 0],
	["Wolf Cloak", "cloak", 48, {"weight":2, "defense":2, "morale":4}, "Old Wolves stitch a lock of a fallen comrade's hair into the hem.", 20, -1, 0],
	["Pilgrim Cross", "neck", 26, {"weight":0, "morale":5}, "A cross worn smooth by a hundred miles of worried thumbs.", 21, -1, 0],
	["Bronze Torc", "neck", 42, {"weight":1, "armor":2, "morale":5}, "Two hounds bite the ends of the bronze. Neither will let go.", 22, -1, 0],
	["Reliquary", "neck", 58, {"weight":1, "defense":2, "morale":6}, "A splinter of the abbey door lies beneath a thin pane of horn.", 23, -1, 0],
	["Leather Coat", "body", 31, {"weight":3, "armor":5}, "The tanner lined the seams with scraps of sailcloth.", 24, -1, 0],
	["Mail Shirt", "body", 59, {"weight":7, "armor":10}, "Tiny copper rings mark the work of four different armorers.", 25, -1, 0],
	["Cuirass", "body", 93, {"weight":10, "armor":16, "defense":-2}, "A ridge down the breast turns a point aside. Bending is another matter.", 26, -1, 0],
	["Padded Vest", "under", 19, {"weight":2, "armor":2}, "Stuffed with combed wool and stitched tight to keep it in place.", 27, -1, 0],
	["Gambeson", "under", 40, {"weight":4, "armor":5, "defense":-1}, "Layers of old linen soften a blow even after the rings give way.", 28, -1, 0],
	["Bracers", "arms", 14, {"weight":1, "armor":1}, "A thumb loop holds the boiled leather snug against the wrist.", 29, -1, 0],
	["Vambraces", "arms", 39, {"weight":3, "armor":4, "defense":1}, "The inside of each elbow is bare to let the arm bend.", 30, -1, 0],
	["Work Gloves", "hands", 13, {"weight":1, "armor":1}, "Tallow darkens the leather palms. The seams are still sound.", 31, -1, 0],
	["Gauntlets", "hands", 40, {"weight":3, "armor":4, "skill":-2}, "A hinged cuff leaves enough room to close a fist around a haft.", 32, -1, 0],
	["Sword Belt", "belt", 27, {"weight":1, "defense":1, "skill":1}, "The buckle slides easily from one hip to the other.", 33, -1, 0],
	["War Belt", "belt", 39, {"weight":2, "armor":2, "power":1, "defense":-1}, "A wide band of hide gives the back something to brace against.", 34, -1, 0],
	["Wool Hose", "legs", 22, {"weight":1, "defense":2}, "Dry wool and a loose knee make for quick footwork on broken ground.", 35, -1, 0],
	["Mail Chausses", "legs", 44, {"weight":3, "armor":4}, "Every link below the knee has turned black from peat water.", 36, -1, 0],
	["Steel Greaves", "legs", 56, {"weight":5, "armor":7, "defense":-2}, "The shin plates are deeply scored where farm scythes struck them.", 37, -1, 0],
	["March Boots", "feet", 15, {"weight":1, "armor":1}, "Three pairs of soles have seen service under the same uppers.", 38, -1, 0],
	["Sabatons", "feet", 40, {"weight":3, "armor":4, "defense":-1}, "The steel toes still bear the dents of a portcullis.", 39, -1, 0],
	["Wedding Band", "ring", 25, {"weight":0, "morale":5}, "Inside the band two names have almost worn away.", 40, -1, 0],
	["Sapphire Ring", "ring", 53, {"weight":0, "skill":4}, "A bowyer used this stone to check the light before each shot.", 41, -1, 0],
	["Ruby Signet", "ring", 58, {"weight":0, "crit":6, "morale":-2}, "Its seal matches the wax on the Jarl's death warrants.", 42, -1, 0],
	["Wolf Fang", "charm", 32, {"weight":0, "crit":4}, "The shepherds of Brookstead give the first fang to the youngest hunter.", 43, -1, 0],
	["Rune Stone", "charm", 43, {"weight":1, "defense":3, "morale":-3}, "Nobody agrees on the last rune. Some read it as a warning.", 44, -1, 0],
	["Ash Raven", "charm", 45, {"weight":0, "piercing":8}, "A ferryman carved this little bird with a broken arrowhead.", 45, -1, 0],
	["Herb Pouch", "pouch", 52, {"weight":1, "mend":1, "morale":-2}, "A fistful of bitter leaves from the sisters' garden at Grey Abbey.", 46, -1, 0],
	["Red Draught", "pouch", 49, {"weight":1, "power":1, "crit":4, "defense":-2}, "The dockers drink it before a brawl. Few remember the walk home.", 47, -1, 0],
	# Main · 48
	["Toll Blade", "main", 37, {"weight":2, "skill":3, "defense":-1}, "A short blade clears the low beams inside the tollhouse.", 0, 0, 0],
	["Deck Sword", "main", 43, {"weight":3, "power":1, "skill":-2, "crit":3}, "Its basket guard is wound with cord for a grip in the spray.", 0, 4, 0],
	["Vigil Sword", "main", 80, {"weight":3, "defense":3, "morale":5}, "The abbey guard draws steel only after the last bell.", 1, 3, 1],
	["Oath Cutter", "main", 94, {"weight":5, "power":2, "piercing":11, "morale":-4}, "The Jarl makes each new officer cut a hanging rope with this blade.", 1, 5, 1],
	["Reeve's Edge", "main", 46, {"weight":3, "skill":2, "crit":5}, "The reeve marked every nick on the blade in his accounts.", 0, 2, 0],
	["The Open Gate", "main", 143, {"weight":4, "power":3, "defense":4, "skill":3}, "Stoneford's watch broke ranks to let the starving through. This led them.", 1, 0, 2],
	["Shaft Axe", "main", 39, {"weight":4, "skill":4, "power":-1}, "The miners cut the haft short to work in narrow galleries.", 2, 1, 0],
	["Boarding Axe", "main", 88, {"weight":6, "power":2, "crit":8, "defense":-2}, "A long spike takes hold of wet oak as readily as mail.", 3, 4, 1],
	["Clearing Axe", "main", 38, {"weight":5, "power":1, "defense":-1}, "Root stains run halfway up the handle from the year the forest burned.", 2, 2, 0],
	["Headsman's Axe", "main", 94, {"weight":8, "power":3, "crit":7, "skill":-4, "morale":-3}, "The last owner refused the Jarl's order. His name is on the haft.", 3, 5, 1],
	["Breach Axe", "main", 44, {"weight":7, "piercing":14, "skill":-2}, "The river watch kept these for breaking through barred doors.", 2, 0, 0],
	["Red Seam", "main", 150, {"weight":8, "power":4, "piercing":14, "skill":-2}, "Iron from a vein that turned the whole stream red went into this edge.", 3, 1, 2],
	["Wolf Spear", "main", 39, {"weight":3, "defense":2, "skill":1}, "A wooden stop keeps a charging wolf at arm's length.", 4, 2, 0],
	["Seal Spear", "main", 42, {"weight":2, "skill":3, "crit":3}, "An ivory barb gleams along the point. The line has been cut away.", 4, 4, 0],
	["Gate Pike", "main", 76, {"weight":5, "power":2, "defense":2, "skill":-2}, "Built to hold the cobbled slope below Stoneford's east gate.", 5, 0, 1],
	["Pilgrim Staff", "main", 34, {"weight":2, "defense":2, "morale":4}, "Pull the brass cap free and a narrow steel point rests beneath.", 4, 3, 0],
	["Drill Lance", "main", 89, {"weight":6, "power":1, "piercing":18}, "A miner's drill head pierced the first black helm to enter the shaft.", 5, 1, 1],
	["Hearth Tax", "main", 142, {"weight":4, "crit":10, "power":2, "skill":4}, "A spear stood at every door while the Jarl's men counted the sons.", 5, 5, 2],
	["Reed Bow", "main", 43, {"weight":2, "skill":4, "defense":-2}, "Waxed linen keeps the reeds tight through the longest squall.", 6, 4, 0],
	["Rabbit Bow", "main", 41, {"weight":1, "skill":5, "power":-1}, "A farm child could string it. The little arrows still fly straight.", 6, 2, 0],
	["Vesper Bow", "main", 85, {"weight":3, "skill":4, "crit":7}, "The abbey's fletcher works by ear since the fever took her sight.", 7, 3, 1],
	["Tower Bow", "main", 98, {"weight":5, "power":2, "piercing":13, "skill":-3}, "The Jarl's archers fire through slits above the prison stair.", 7, 5, 1],
	["Wall Bow", "main", 40, {"weight":3, "defense":2, "crit":4}, "A brass loop lets a sentry hang it from a merlon in the rain.", 6, 0, 0],
	["The Third Winter", "main", 149, {"weight":4, "power":3, "crit":9, "skill":2}, "For three winters the same bow fed seven families in Brookstead.", 7, 2, 2],
	# Off · 72
	["Oar Buckler", "off", 29, {"weight":1, "armor":1, "defense":3}, "An old oar blade, split and pinned around a boss of whalebone.", 8, 4, 0],
	["Willow Shield", "off", 33, {"weight":2, "armor":3, "defense":2}, "Green willow bends around a blow, then springs back.", 8, 2, 0],
	["Tower Shield", "off", 83, {"weight":8, "armor":11, "defense":4, "skill":-5}, "Arrow shafts still rattle in the leather pocket beneath the rim.", 9, 0, 1],
	["Alms Shield", "off", 38, {"weight":3, "armor":3, "morale":6}, "Pilgrims hammered pennies along the rim for the souls of their dead.", 8, 3, 0],
	["Pit Shield", "off", 92, {"weight":6, "armor":8, "defense":1, "ward":1, "skill":-4}, "Once a sled for hauling ore. The runners now brace its back.", 9, 1, 1],
	["The Third Wall", "off", 140, {"weight":7, "armor":9, "defense":6, "skill":-2, "morale":6}, "When two walls fell, the household guard locked shields across the pass.", 9, 5, 2],
	["Goose Quiver", "off", 29, {"weight":1, "skill":3}, "Each arrow carries three grey feathers from the same wing.", 10, 2, 0],
	["Toll Quiver", "off", 35, {"weight":2, "piercing":5, "crit":3}, "The bailiff marked every arrow so he could bill the bereaved.", 10, 0, 0],
	["Tarred Quiver", "off", 74, {"weight":2, "power":1, "skill":3}, "An oiled flap keeps the fletching dry even when the deck floods.", 11, 4, 1],
	["Quiet Quiver", "off", 31, {"weight":1, "defense":2, "morale":2}, "Soft wool holds the shafts apart on the long walk past the graves.", 10, 3, 0],
	["Iron Quiver", "off", 81, {"weight":3, "piercing":14, "crit":4}, "Black iron heads weigh twice as much as the valley's hunting points.", 11, 1, 1],
	["Twelve Verdicts", "off", 126, {"weight":3, "power":2, "crit":8, "piercing":8}, "The garrison issued one sheaf for every twelve names on the list.", 11, 5, 2],
	# Head · 84
	["Briar Cap", "head", 27, {"weight":1, "armor":2, "defense":1}, "A second brim folds down to keep thorns out of the eyes.", 12, 2, 0],
	["Seal Cap", "head", 25, {"weight":1, "armor":1, "skill":3}, "Pale seal fur lines the brow against the glare off the bay.", 12, 4, 0],
	["Sister's Coif", "head", 63, {"weight":1, "armor":3, "morale":7}, "A sister sewed each prayer into the lining in letters too small to read.", 12, 3, 1],
	["River Helm", "head", 35, {"weight":3, "armor":5, "skill":-1}, "A narrow iron skirt catches blows aimed at the nape.", 13, 0, 0],
	["Lamp Helm", "head", 77, {"weight":3, "armor":4, "skill":4, "morale":3}, "The lamp is gone. A thumb of warm brass remains above the eyes.", 13, 1, 1],
	["Storm Helm", "head", 39, {"weight":2, "armor":3, "crit":3}, "A grapnel left a deep score above the left ear.", 13, 4, 0],
	["Prison Helm", "head", 95, {"weight":5, "armor":9, "defense":2, "morale":-4}, "The shut visor hides the turnkey's face from his neighbors.", 14, 5, 1],
	["The Deep Breath", "head", 139, {"weight":5, "armor":9, "ward":1, "morale":6}, "One miner kept breathing under the fallen roof for six nights.", 14, 1, 2],
	["Bridge Helm", "head", 86, {"weight":4, "armor":7, "defense":2, "skill":-1}, "A milk-white stripe helped the bridge guard find one another in fog.", 14, 0, 1],
	# Shoulders · 93
	["Watch Mantle", "shoulders", 30, {"weight":2, "armor":3}, "Strips of hide overlap like the shingles on the guardhouse.", 15, 0, 0],
	["Ox Yoke", "shoulders", 29, {"weight":1, "armor":1, "power":1, "skill":-2}, "The oxhide bears deep grooves from a lifetime of carrying grain.", 15, 2, 0],
	["Deck Pads", "shoulders", 70, {"weight":2, "armor":3, "defense":3}, "Sailmakers stitched these from the cuffs of discarded sea boots.", 15, 4, 1],
	["Dark Spaulders", "shoulders", 83, {"weight":5, "armor":7, "defense":1, "skill":-2}, "Smoke darkens the steel so a sentry's lantern will not betray it.", 16, 5, 1],
	["Pit Plates", "shoulders", 45, {"weight":4, "armor":5, "morale":3}, "Broad enough to take the first shower of loose stone.", 16, 1, 0],
	["The Burden", "shoulders", 132, {"weight":5, "armor":8, "ward":1, "skill":-2}, "The gate captain wore both plates after his brother lost an arm.", 16, 0, 2],
	["Fox Pelt", "shoulders", 36, {"weight":1, "armor":1, "skill":2, "morale":3}, "The white tail once marked a fox that raided every coop in Brookstead.", 17, 2, 0],
	["Winter Fur", "shoulders", 74, {"weight":2, "armor":2, "morale":8, "defense":1}, "Two pilgrims made one blanket last through a winter in the cloister.", 17, 3, 1],
	["Bear Collar", "shoulders", 39, {"weight":3, "armor":3, "morale":5}, "The skin came ashore in a barrel of herring with no mark of ownership.", 17, 4, 0],
	# Cloak · 102
	["Marsh Hood", "cloak", 34, {"weight":1, "defense":2, "skill":1}, "Dyed in peat, the hood vanishes against the reeds at dusk.", 18, 3, 0],
	["Thorn Cloak", "cloak", 78, {"weight":1, "skill":4, "crit":5}, "Burrs cling to the wool. Underneath, the lining is soft as milkweed.", 18, 2, 1],
	["Sail Cloak", "cloak", 38, {"weight":2, "armor":2, "defense":1}, "A reef knot fastens a square of sail from a ship lost off Brinehaven.", 18, 4, 0],
	["Watch Cape", "cloak", 41, {"weight":1, "morale":6, "skill":2}, "The red dye still stains a wet shirt after a dozen crossings.", 19, 0, 0],
	["Blood Cape", "cloak", 82, {"weight":2, "crit":9, "morale":-3}, "A red cape bought a place at the Jarl's table. Blood bought the cape.", 19, 5, 1],
	["The Abbot's Red", "cloak", 127, {"weight":1, "morale":11, "ward":1}, "The abbot laid this cloth across the steps before the soldiers came.", 19, 3, 2],
	["Cinder Cloak", "cloak", 83, {"weight":2, "armor":3, "defense":2, "morale":2}, "Tiny holes in the hem mark a hundred nights beside the forge.", 20, 1, 1],
	["Drover's Wrap", "cloak", 40, {"weight":2, "armor":1, "morale":7}, "It smells of woodsmoke and the long grass beyond the river.", 20, 2, 0],
	["Tide Cloak", "cloak", 126, {"weight":1, "defense":4, "morale":7, "armor":1}, "Small lead weights keep the hem from snapping in a crosswind.", 20, 4, 2],
	# Neck · 111
	["Tin Saint", "neck", 33, {"weight":0, "morale":4, "defense":1}, "A worn face looks up from a disc of beaten tin.", 21, 3, 0],
	["Watch Token", "neck", 36, {"weight":0, "skill":2, "morale":3}, "The bearer once crossed the bridge at night without giving a name.", 21, 0, 0],
	["Seed Locket", "neck", 72, {"weight":0, "morale":8, "crit":4}, "A single grain of barley waits under the lid for a peaceful spring.", 21, 2, 1],
	["Copper Coil", "neck", 44, {"weight":1, "armor":1, "defense":2}, "The smith twisted two lengths of mine wire into a tight coil.", 22, 1, 0],
	["Whaler's Torc", "neck", 86, {"weight":1, "power":1, "piercing":6}, "Two small silver fins meet where a harpoon scar crosses the bronze.", 22, 4, 1],
	["The Price of Kin", "neck", 135, {"weight":2, "armor":3, "power":2, "morale":-3}, "A hostage's father paid his weight in silver. Only this came back.", 22, 5, 2],
	["Town Seal", "neck", 79, {"weight":1, "defense":3, "morale":3}, "The wax on the back carries the imprint of Stoneford's open gates.", 23, 0, 1],
	["Votive Case", "neck", 86, {"weight":1, "ward":1, "morale":2}, "A candle stub from the crypt lies inside, wrapped in a strip of linen.", 23, 3, 1],
	["Jailer's Cage", "neck", 48, {"weight":1, "crit":6, "morale":-3}, "The little cage rattles when the wearer climbs a stair.", 23, 5, 0],
	# Body · 120
	["Drover's Coat", "body", 41, {"weight":3, "armor":6, "morale":2}, "Every patch came from an animal the drover raised by hand.", 24, 2, 0],
	["Shark Jerkin", "body", 39, {"weight":2, "armor":4, "defense":2}, "The hide rasps against the grain. A knife can catch there.", 24, 4, 0],
	["Wayfarer Coat", "body", 78, {"weight":3, "armor":7, "defense":2, "skill":2}, "Two hidden pockets held letters for families beyond the pass.", 24, 3, 1],
	["Rivet Mail", "body", 98, {"weight":8, "armor":13, "ward":1, "skill":-2}, "Iron Crag's smiths close each ring with a wedge of hardened steel.", 25, 1, 1],
	["Short Mail", "body", 55, {"weight":5, "armor":8, "defense":1}, "The hem stops above the hip so a guard can mount in haste.", 25, 0, 0],
	["Tide Mail", "body", 86, {"weight":6, "armor":10, "morale":5, "defense":2}, "The links still smell of the whale oil that kept them from rusting.", 25, 4, 1],
	["Black Plate", "body", 115, {"weight":11, "armor":18, "defense":-1, "skill":-2}, "Pairs of needle holes show where the raven crest was unpicked.", 26, 5, 1],
	["The Narrow Bridge", "body", 169, {"weight":10, "armor":17, "ward":1, "defense":2}, "One man in this harness held the span until the last wagon crossed.", 26, 0, 2],
	["Forge Plate", "body", 112, {"weight":10, "armor":16, "power":1, "skill":-3}, "The armorers left a hammer mark over the heart as a maker's seal.", 26, 1, 1],
	# Under · 129
	["Sail Vest", "under", 29, {"weight":1, "armor":2, "skill":1}, "Soft canvas lies flat under the arm when a sailor hauls a line.", 27, 4, 0],
	["Flax Vest", "under", 34, {"weight":2, "armor":3, "morale":3}, "The sisters grew the flax in the quiet corner beside the graves.", 27, 3, 0],
	["Lambswool", "under", 68, {"weight":2, "armor":4, "defense":1, "morale":4}, "In the folds a shepherd stitched a tuft of his first lamb's wool.", 27, 2, 1],
	["Guard Doublet", "under", 43, {"weight":3, "armor":4, "defense":1}, "The black stitching marks its wearer as fit for the inner gate.", 28, 5, 0],
	["Coal Doublet", "under", 79, {"weight":4, "armor":6, "morale":3}, "Dust from the lower galleries has worked into every stitch.", 28, 1, 1],
	["Nine Layers", "under", 121, {"weight":4, "armor":7, "ward":1}, "A woman in Stoneford quilted nine torn banners into one coat.", 28, 0, 2],
	# Arms · 135
	["Yew Bracer", "arms", 31, {"weight":1, "armor":1, "skill":3}, "A polished strip of yew keeps the bowstring clear of the wrist.", 29, 2, 0],
	["Dock Wraps", "arms", 31, {"weight":1, "armor":1, "defense":2}, "Strong hemp strips cover the scars left by snapping rope.", 29, 4, 0],
	["Vigil Wraps", "arms", 71, {"weight":1, "armor":2, "morale":6, "skill":3}, "The ink on the wrist names a pilgrim who never reached the abbey.", 29, 3, 1],
	["Iron Sleeves", "arms", 46, {"weight":4, "armor":6, "skill":-2}, "Cast from spare metal meant to line a lifting cage.", 30, 1, 0],
	["Guard Cuffs", "arms", 84, {"weight":3, "armor":4, "crit":6, "skill":1}, "A raised rim catches a blade before it can bite into the hand.", 30, 5, 1],
	["The Right Hand", "arms", 123, {"weight":3, "armor":5, "defense":3, "power":1}, "The bailiff gave one to each deputy. A deserter collected the pair.", 30, 0, 2],
	# Hands · 141
	["Script Gloves", "hands", 29, {"weight":1, "armor":1, "skill":2, "morale":2}, "The ink on the thumb is older than the blood on the palm.", 31, 3, 0],
	["Line Gloves", "hands", 32, {"weight":1, "armor":1, "crit":4}, "A rough palm keeps the harpoon steady as the boat rolls.", 31, 4, 0],
	["Hawk Gloves", "hands", 73, {"weight":1, "armor":2, "crit":5, "skill":2}, "The long cuffs are scored by the feet of a hunting hawk.", 31, 2, 1],
	["Forge Mitts", "hands", 46, {"weight":3, "armor":3, "power":1, "skill":-2}, "A layer of hide inside the steel keeps hot scale off the knuckles.", 32, 1, 0],
	["Gate Fists", "hands", 85, {"weight":3, "armor":4, "power":1, "defense":1}, "The knuckle plates carry the same studs as the bolts in the town gate.", 32, 0, 1],
	["The Closed Fist", "hands", 130, {"weight":4, "armor":5, "power":2, "skill":-2}, "Captains of the tower swore their oaths with these fists raised.", 32, 5, 2],
	# Belt · 147
	["Sling Belt", "belt", 29, {"weight":1, "skill":2, "crit":2}, "A strip of worn leather shows where a sling used to hang.", 33, 2, 0],
	["Rope Belt", "belt", 33, {"weight":1, "defense":2, "morale":2}, "The free end is long enough to throw to a man overboard.", 33, 4, 0],
	["Cord of Vows", "belt", 69, {"weight":0, "morale":7, "defense":1}, "A knot for each vow. Only the one over the heart remains tied.", 33, 3, 1],
	["Carver Belt", "belt", 46, {"weight":2, "armor":1, "power":1, "crit":2}, "Each loop once held a different knife from the mine kitchens.", 34, 1, 0],
	["Guard Girdle", "belt", 84, {"weight":2, "armor":3, "power":1, "skill":1}, "The guard wore this belt high to keep the scabbard clear of the knee.", 34, 5, 1],
	["The Weight of Law", "belt", 125, {"weight":3, "armor":3, "defense":2, "ward":1}, "The bailiff wore the iron scales of his office around his waist.", 34, 0, 2],
	# Legs · 153
	["Deck Hose", "legs", 28, {"weight":1, "skill":2, "defense":1}, "Sailcloth patches cover the knees worn through at the capstan.", 35, 4, 0],
	["Field Hose", "legs", 30, {"weight":1, "defense":1, "morale":4}, "The dye is the brown of a freshly turned field.", 35, 2, 0],
	["Pilgrim Hose", "legs", 68, {"weight":1, "defense":3, "morale":4}, "The last mile to Grey Abbey is often walked on the knees.", 35, 3, 1],
	["Ore Chausses", "legs", 46, {"weight":4, "armor":6, "defense":-1}, "Dust gathers in the steel links until they weigh like stone.", 36, 1, 0],
	["Tower Mail", "legs", 78, {"weight":3, "armor":5, "defense":2}, "Each knee carries the mark of a wolf in copper links.", 36, 5, 1],
	["Rider's Mail", "legs", 82, {"weight":3, "armor":4, "morale":4, "skill":2}, "The bare inner thighs spare the flanks of a tired horse.", 36, 0, 1],
	["Iron Greaves", "legs", 91, {"weight":5, "armor":8, "morale":2}, "The plates are stamped with the number of the shaft that paid for them.", 37, 1, 1],
	["The Long Stair", "legs", 136, {"weight":5, "armor":8, "ward":1, "defense":1}, "The garrison wore these climbing the four hundred steps to the prison.", 37, 5, 2],
	["Watch Greaves", "legs", 51, {"weight":4, "armor":6, "skill":-1}, "A deep nick marks where a runaway wagon caught the guard.", 37, 0, 0],
	# Feet · 162
	["Moor Boots", "feet", 25, {"weight":1, "armor":1, "defense":1}, "Wide soles carry a shepherd over the treacherous peat.", 38, 2, 0],
	["Seal Boots", "feet", 31, {"weight":1, "armor":1, "skill":2}, "The soles grip a deck slick with ice and fish scales.", 38, 4, 0],
	["Votive Boots", "feet", 73, {"weight":1, "armor":2, "defense":2, "morale":4}, "The maker lined the heels with scraps of a pilgrim banner.", 38, 3, 1],
	["Pit Boots", "feet", 42, {"weight":3, "armor":5, "defense":-1}, "Iron toes keep loose stone from crushing a miner's feet.", 39, 1, 0],
	["Bridge Boots", "feet", 80, {"weight":3, "armor":4, "defense":2}, "Under each nailed sole a strip of rawhide grips wet cobbles.", 39, 0, 1],
	["The Last Mile", "feet", 127, {"weight":3, "armor":5, "defense":3, "morale":6}, "A prisoner stole these boots and walked home across the frozen pass.", 39, 5, 2],
	# Ring · 168
	["Guild Band", "ring", 34, {"weight":0, "skill":2, "morale":2}, "A goldsmith's tiny hammer is cut into the inner rim.", 40, 0, 0],
	["Harvest Ring", "ring", 33, {"weight":0, "morale":6, "defense":-1}, "A sheaf of wheat glints whenever its bearer raises a hand.", 40, 2, 0],
	["Salt Ring", "ring", 76, {"weight":0, "crit":6, "skill":2}, "Smugglers paid in gold bands when coins would draw too many eyes.", 40, 4, 1],
	["Abbess's Ring", "ring", 75, {"weight":0, "morale":7, "defense":2}, "Warmed by countless hands, the band has worn thin at the joint.", 40, 3, 1],
	["Blue Glass", "ring", 49, {"weight":0, "skill":3, "crit":2}, "The harbor jeweler never called it a sapphire. His customers did.", 41, 4, 0],
	["Still Eye", "ring", 86, {"weight":0, "skill":5, "defense":1}, "A painted pupil lies beneath the stone, steady even when the hand shakes.", 41, 3, 1],
	["The Buried Sky", "ring", 129, {"weight":0, "skill":6, "piercing":10}, "A miner kept this speck of blue in his palm for days below ground.", 41, 1, 2],
	["Red Wax Seal", "ring", 55, {"weight":0, "crit":5, "piercing":4, "morale":-2}, "An empty order with this seal can send a man to the tower.", 42, 5, 0],
	["Court Signet", "ring", 86, {"weight":0, "crit":7, "morale":3}, "One tap of the judge's ring used to silence a room.", 42, 0, 1],
	["Slag Ring", "ring", 89, {"weight":0, "power":1, "crit":3, "morale":-2}, "The red stone formed on the lip of a cracked furnace.", 42, 1, 1],
	["Widow's Claim", "ring", 137, {"weight":0, "power":1, "crit":10}, "A widow returned the Jarl's writ with her own seal pressed over his.", 42, 5, 2],
	# Charm · 179
	["Fox Tooth", "charm", 30, {"weight":0, "crit":3, "skill":1}, "The farmer who lost a dozen hens gained this one small tooth.", 43, 2, 0],
	["Shark Tooth", "charm", 34, {"weight":0, "piercing":6, "morale":1}, "The tooth was still lodged in the keel when the boat came ashore.", 43, 4, 0],
	["Cave Fang", "charm", 73, {"weight":0, "crit":5, "piercing":7}, "No living beast in the mountains has teeth that fit this jaw.", 43, 1, 1],
	["White Hunger", "charm", 132, {"weight":0, "power":1, "crit":8, "piercing":5}, "The master of hounds took this fang from the wolf that killed his pack.", 43, 5, 2],
	["Hearth Stone", "charm", 38, {"weight":1, "morale":6, "armor":1}, "A chip from the old forge, carried north in a pocketful of ash.", 44, 1, 0],
	["Prayer Stone", "charm", 76, {"weight":1, "defense":3, "morale":5}, "Each pilgrim rubbed one groove a little deeper on the way to the crypt.", 44, 3, 1],
	["Grave Rune", "charm", 85, {"weight":1, "ward":1, "crit":4, "morale":-4}, "The carver's name appears on both sides of the stone.", 44, 5, 1],
	["Crow Token", "charm", 43, {"weight":0, "morale":3, "piercing":5}, "The bailiff's spies pass these carved birds beneath the table.", 45, 0, 0],
	["Field Raven", "charm", 40, {"weight":0, "defense":1, "crit":4}, "A child left this black bird in the straw where the soldiers slept.", 45, 2, 0],
	["Storm Bird", "charm", 81, {"weight":0, "piercing":9, "skill":3}, "The captain let a raven loose each dawn until it failed to return.", 45, 4, 1],
	["The Witness", "charm", 136, {"weight":0, "ward":1, "morale":6, "skill":3}, "The sisters hung this bird above the ledger of the missing.", 45, 3, 2],
	# Pouch · 190
	["Nettle Bag", "pouch", 40, {"weight":1, "morale":6, "skill":1}, "The sharp stink of crushed nettles keeps a tired watchman awake.", 46, 2, 0],
	["Salt Pouch", "pouch", 41, {"weight":1, "piercing":4, "crit":3}, "Salt and fine sand keep a slick haft from turning in wet hands.", 46, 4, 0],
	["Watch Kit", "pouch", 76, {"weight":2, "morale":4, "armor":1, "mend":1}, "A spare bandage and a square of clean wool for the night watch.", 46, 0, 1],
	["Poultice Bag", "pouch", 83, {"weight":1, "mend":1, "defense":1}, "The sisters change the moss at every stop on the pilgrim road.", 46, 3, 1],
	["The Last Dressing", "pouch", 133, {"weight":2, "mend":2, "armor":2}, "A miner's wife packed two strips of linen for a man who never came up.", 46, 1, 2],
	["Dock Rum", "pouch", 45, {"weight":1, "morale":8, "crit":3, "defense":-1}, "The harbor master fines anyone caught watering it down.", 47, 4, 0],
	["Black Tonic", "pouch", 43, {"weight":1, "power":1, "morale":4, "skill":-3}, "A shot before the shift makes the pick feel light in the hands.", 47, 1, 0],
	["Thorn Syrup", "pouch", 76, {"weight":1, "crit":6, "skill":3}, "Shaken in the light, the cordial gleams like a handful of garnets.", 47, 2, 1],
	["Bitter Wine", "pouch", 90, {"weight":1, "power":1, "crit":6, "morale":-3}, "A cup went round the tower before each winter execution.", 47, 5, 1],
	["Dawn in a Bottle", "pouch", 136, {"weight":1, "mend":2, "morale":5}, "The infirmary opens a fresh bottle when the morning bell begins to sound.", 47, 3, 2],
]

# Each bundle restores the original balance of the eight recruits, including
# the shields on the front line and the lighter coats worn by archers.
const KITS := [
	[0, 8, 13, 25, 27, 38],
	[6, 10, 24, 27, 29, 38],
	[2, 12, 25, 31, 38],
	[4, 8, 12, 24, 38],
	[0, 8, 12, 25, 27, 29, 38],
	[6, 10, 12, 24, 29, 38],
	[4, 8, 13, 24, 27, 38],
	[2, 13, 25, 27, 38],
]
const RESERVE := [1, 9, 93, 103, 22, 34, 35, 189, 192]


static func compatible(main: Dictionary, off: Dictionary) -> bool:
	if off.is_empty():
		return true
	match main.get("weapon", ""):
		"bow": return off.get("kind") == "quiver"
		"sword", "spear", "": return off.get("kind") == "shield"
		_: return false


static func _item(base_id: int) -> Dictionary:
	var row: Array = GEAR[base_id]
	var icon: int = row[5]
	var weapon: String = WEAPONS[icon / 2] if row[1] == "main" else ""
	var kind := ""
	if row[1] == "off":
		kind = "shield" if icon < 10 else "quiver"
	return {
		"id":0, "name":row[0], "slot":row[1], "icon":icon,
		"base_id":base_id, "region":row[6], "trophy_id":-1,
		"rarity":row[7], "level":1, "price":row[2], "desc":row[4],
		"weapon":weapon, "kind":kind, "stats":row[3].duplicate(),
	}


static func _bundle(ids: Array) -> Array:
	var items := []
	for base_id in ids:
		items.append(_item(base_id))
	return items


static func base_items() -> Array:
	return _bundle(range(GEAR.size()))


static func relics() -> Array:
	var result := []
	for trophy_id in TROPHIES.size() * 2:
		result.append(_trophy(trophy_id))
	return result


static func starter(face: int) -> Array:
	return _bundle(KITS[face]) if face >= 0 and face < KITS.size() else []


static func reserve() -> Array:
	return _bundle(RESERVE)


# Prefixes change how a piece plays. A heavy weapon can break the weight
# budget, and a lighter helm might bring a sixth action point back into reach.
# Each family has one table for Fine workmanship and one for Rare.
const PREFIXES := {
	"weapon": [
		[["True", {"skill":4}], ["Heavy", {"power":2, "skill":-3, "weight":2}],
		 ["Hunter's", {"crit":5}], ["Barbed", {"piercing":8}]],
		[["Champion's", {"power":2, "crit":6}], ["Master's", {"skill":7, "piercing":5}],
		 ["Giant's", {"power":3, "weight":2, "skill":-4}], ["Viper's", {"piercing":15, "power":1}]],
	],
	"armor": [
		[["Bound", {"armor":2, "weight":1}], ["Etched", {"morale":4, "armor":1}],
		 ["Light", {"defense":1, "weight":-1}], ["Fitted", {"defense":2}]],
		[["Knight's", {"armor":4, "weight":2, "defense":1}], ["Warded", {"ward":1, "weight":1}],
		 ["Scout's", {"armor":1, "defense":2, "weight":-1}], ["Captain's", {"defense":2, "morale":6}]],
	],
	"field": [
		[["Ranger's", {"skill":3}], ["Outlaw's", {"piercing":6}],
		 ["Butcher's", {"crit":4}], ["Veteran's", {"morale":4, "skill":1}]],
		[["Slayer's", {"power":1, "crit":5}], ["Marksman's", {"crit":5, "skill":4}],
		 ["Warden's", {"defense":2, "piercing":8}], ["Sentry's", {"skill":4, "defense":2}]],
	],
	"token": [
		[["Blessed", {"morale":5}], ["Thief's", {"crit":3}],
		 ["Exile's", {"defense":2, "morale":-2}], ["Seer's", {"skill":2}]],
		[["Saint's", {"defense":2, "morale":5}], ["Duelist's", {"crit":6, "skill":3}],
		 ["Widow's", {"ward":1, "morale":-3}], ["Heir's", {"morale":5, "piercing":6}]],
	],
}

# The first rack carries a local weapon, the second a different weapon class.
const LOCAL_WEAPON := ["sword", "axe", "bow", "spear", "spear", "sword"]

# Trophies are never sold by traders. Each pair belongs to one settlement.
# Stats replace the ordinary pattern, rather than stacking with a random prefix.
const TROPHIES := [
	[
		[1, "The Last Toll", {"weight":4,"power":4,"piercing":16,"morale":4},
		 "The ferryman drew this sword from the river with a toll coin in its hilt."],
		[9, "Gate of Ash", {"weight":7,"armor":10,"defense":6,"ward":1,"skill":-3},
		 "The watch made this shield from the iron facing of Stoneford's burnt gate."],
	],
	[
		[3, "Fault Line", {"weight":9,"power":6,"crit":12,"skill":-4},
		 "A miner used this axe to cut the chain before the cage fell."],
		[14, "The Black Helm", {"weight":6,"armor":10,"ward":2,"skill":-3},
		 "A roll of names lies inside the rim. The last is the foreman's own son."],
	],
	[
		[7, "Last Sheaf", {"weight":3,"power":3,"skill":6,"crit":9},
		 "The reeve hid this bow in the last grain cart to leave Brookstead."],
		[17, "Winter's Due", {"weight":2,"armor":4,"defense":3,"morale":11},
		 "A grey wolf once took a lamb each winter. One year the flock took him."],
	],
	[
		[23, "The Ninth Bell", {"weight":1,"ward":1,"mend":1,"morale":8},
		 "The sisters cast this from the cracked bell that warned them of the raid."],
		[46, "Mercy's Purse", {"weight":1,"mend":2,"defense":2,"morale":5},
		 "The healer sewed the pouch from a strip of her own burial shroud."],
	],
	[
		[5, "Undertow", {"weight":5,"power":4,"piercing":22,"defense":-1},
		 "The harbor chain snapped. This spear kept the first raider off the quay."],
		[11, "Gull's Quiver", {"weight":2,"skill":5,"crit":10,"piercing":18},
		 "Smugglers wrapped the arrowheads in salt cloth to hide their silver tips."],
	],
	[
		[42, "The Jarl's Seal", {"weight":0,"power":2,"crit":12,"morale":-5},
		 "The last order to bear this seal commanded the death of every prisoner."],
		[20, "Cloak of the Free", {"weight":2,"armor":6,"ward":1,"morale":14},
		 "Each prisoner cut a thread from a shackle rag and tied it to the hem."],
	],
]


static func _family(item: Dictionary) -> String:
	if item.slot == "main":
		return "weapon"
	if item.kind == "quiver" or item.slot in ["hands", "belt", "pouch"]:
		return "field"
	if item.slot in ["cloak", "neck", "ring", "charm"]:
		return "token"
	return "armor"


# Named regional pieces begin at their own grade. They only gain a prefix
# for workmanship above that grade, with prices rising by the difference.
static func _roll(base_id: int, rank: int, rng: RandomNumberGenerator) -> Dictionary:
	var item := _item(base_id)
	var gain: int = rank - item.rarity
	if gain <= 0:
		return item
	var choices: Array = PREFIXES[_family(item)][gain - 1]
	var bonus: Array = choices[rng.randi_range(0, choices.size() - 1)]
	var prefix: String = bonus[0]
	if "'s " in item.name and prefix.ends_with("'s"):
		prefix = "Royal" if rank == 2 else "Fine"
	item.name = prefix + " " + item.name
	var premium := [0, 31, 84]
	item.price += premium[rank] - premium[item.rarity]
	item.rarity = rank
	for stat in bonus[1]:
		item.stats[stat] = item.stats.get(stat, 0) + bonus[1][stat]
		if item.stats[stat] == 0 and stat != "weight":
			item.stats.erase(stat)
	return item


static func _trophy(trophy_id: int) -> Dictionary:
	var region := trophy_id / 2
	var row: Array = TROPHIES[region][trophy_id % 2]
	var item := _item(row[0])
	item.trophy_id = trophy_id
	item.region = region
	item.rarity = 3
	item.name = row[1]
	item.stats = row[2].duplicate()
	item.desc = row[3]
	item.price += 175
	return item


static func _generator(site: int, tick: int, seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 65537 + site * 10007 + tick * 191
	return rng


# Regional pieces appear most often at home. Visiting any market still gives
# access to imported equipment. A fixed seed prevents rerolling by reopening.
static var _patterns := _index_slots()


static func _index_slots() -> Dictionary:
	var result := {}
	for slot in SLOTS:
		result[slot] = []
	for base_id in GEAR.size():
		result[GEAR[base_id][1]].append(base_id)
	return result


static func _pick(slot: String, site: int, rank: int, rng: RandomNumberGenerator,
		local_only := false, family := "", excluded_weapon := "") -> Dictionary:
	var local := []
	var higher_grade := []
	var available := []
	for id in _patterns[slot]:
		var row: Array = GEAR[id]
		if slot == "main":
			var weapon: String = WEAPONS[row[5] / 2]
			if weapon == excluded_weapon or (family != "" and family != weapon):
				continue
		if slot == "off" and family != "" and (family == "shield") != (row[5] < 10):
			continue
		if row[6] == site:
			if row[7] <= rank:
				local.append(id)
			elif local_only:
				higher_grade.append(id)
		if row[7] <= rank:
			available.append(id)
	if local_only and local.is_empty():
		local = higher_grade
	var prefer_local := local_only or rng.randi_range(1, 100) <= 58
	var pool := local if prefer_local and not local.is_empty() else available
	return _roll(pool[rng.randi_range(0, pool.size() - 1)], rank, rng)


static func _draw_slot(slots: Array, rng: RandomNumberGenerator) -> String:
	return slots.pop_at(rng.randi_range(0, slots.size() - 1))


static func stock(site: int, day: int, seed_value: int) -> Array:
	if site < 0 or site >= LOCAL_WEAPON.size():
		return []
	var rng := _generator(site, day, seed_value)
	var slots := SLOTS.duplicate()
	for fixed in ["main", "off", "body"]:
		slots.erase(fixed)
	var items := []
	var progress := clampi((day - 1) / 4, 0, 4)
	for i in 12:
		var chance := rng.randi_range(1, 100)
		var rank := 2 if chance <= 5 + progress * 3 else (1 if chance <= 37 + progress * 6 else 0)
		match i:
			0: items.append(_pick("main", site, maxi(1, rank), rng, true, LOCAL_WEAPON[site]))
			1: items.append(_pick("main", site, rank, rng, false, "", items[0].weapon))
			2:
				var for_weapon: String = items[1].weapon if items[0].weapon == "axe" else items[0].weapon
				if items[1].weapon == "bow" and rng.randf() < 0.5:
					for_weapon = "bow"
				var kind := "quiver" if for_weapon == "bow" else "shield"
				items.append(_pick("off", site, rank, rng, false, kind))
			3: items.append(_pick("body", site, rank, rng))
			4: items.append(_pick(_draw_slot(slots, rng), site, 2, rng, true))
			5, 6: items.append(_pick(_draw_slot(slots, rng), site, rank, rng, true))
			_: items.append(_pick(_draw_slot(slots, rng), site, rank, rng))
	return items


static func loot(site: int, difficulty: int, oath_kept: bool, seed_value: int) -> Array:
	if site < 0 or site >= TROPHIES.size():
		return []
	var threat := clampi(difficulty, 1, 5)
	var rng := _generator(site, threat, seed_value)
	var slots := SLOTS.duplicate()
	var items := []
	var trophy_chance: int = [0, 3, 7, 14, 25, 100][threat]
	var has_trophy := rng.randi_range(1, 100) <= trophy_chance
	if has_trophy:
		items.append(_trophy(site * 2 + rng.randi_range(0, 1)))
	else:
		# A local weapon or armor piece is guaranteed even on the first job.
		var primary: Array = ["main", "main", "off", "head", "body"]
		var slot: String = primary[rng.randi_range(0, primary.size() - 1)]
		var rank := 2 if rng.randi_range(1, 100) <= 9 + threat * 12 else 1
		items.append(_pick(slot, site, rank, rng, true))
	slots.erase(items[0].slot)
	var count := 3 if threat >= 3 else 2
	while items.size() < count:
		var slot := _draw_slot(slots, rng)
		var roll := rng.randi_range(1, 100)
		var rank := 2 if roll <= threat * 7 else (1 if roll <= 42 + threat * 12 else 0)
		items.append(_pick(slot, site, rank, rng))
	# Roll the oath reward last so it cannot replace or diminish ordinary loot.
	if oath_kept:
		var prizes := []
		for i in 2:
			if GEAR[TROPHIES[site][i][0]][1] in slots:
				prizes.append(site * 2 + i)
		if not has_trophy and not prizes.is_empty() and rng.randi_range(1, 100) <= 7 + threat * 6:
			items.append(_trophy(prizes[rng.randi_range(0, prizes.size() - 1)]))
		else:
			var slot := _draw_slot(slots, rng)
			var rank := 2 if rng.randi_range(1, 100) <= 27 + threat * 12 else 1
			items.append(_pick(slot, site, rank, rng, true))
	return items
