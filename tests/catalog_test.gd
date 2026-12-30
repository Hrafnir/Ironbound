extends SceneTree
## godot --headless --path Ironbound -s res://tests/catalog_test.gd
const Catalog = preload("res://catalog.gd")
const BOUNDS := {
	"weight":[0,12], "armor":[0,20], "skill":[-8,12], "defense":[-4,7],
	"morale":[-6,14], "power":[-1,6], "crit":[0,30], "piercing":[0,30],
	"ward":[0,2], "mend":[0,2],
}

var icons := {}
var relics := {}
var markets := {}


func _init() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var passed = _catalog() and _starting_gear() and _merchants() and _rewards()
	if passed:
		print("PASS  Catalog · 200 distinct patterns, 8 kits, 16 slots per region, 12 relics, 6 markets, oaths and rarity")
	quit(0 if passed else 1)


func _check(item: Dictionary):
	assert(item.id == 0 and item.level == 1 and item.price > 0)
	assert(item.icon in range(48) and item.rarity in range(4))
	assert(item.name.length() in range(1, 26) and item.desc.length() in range(1, 79), item.name)
	assert(item.slot in Catalog.SLOTS and item.stats.has("weight"))
	assert((item.weapon in ["axe","sword","bow","spear"]) if item.slot == "main" else item.weapon.is_empty())
	assert((item.kind in ["quiver","shield"]) if item.slot == "off" else item.kind.is_empty())
	for key in item.stats:
		assert(key in BOUNDS and item.stats[key] is int)
		assert(item.stats[key] >= BOUNDS[key][0] and item.stats[key] <= BOUNDS[key][1], item.name + " " + key)
	icons[item.icon] = true
	if item.rarity == 3:
		relics[item.name] = true
	return true


func _catalog():
	var patterns := Catalog.base_items()
	var trophies := Catalog.relics()
	assert(patterns.size() == 200 and trophies.size() == 12)
	var names := {}
	var descriptions := {}
	var region_slots := [{}, {}, {}, {}, {}, {}]
	for i in patterns.size():
		var item: Dictionary = patterns[i]
		assert(_check(item))
		assert(item.base_id == i and item.trophy_id == -1 and item.rarity < 3)
		assert(item.name not in names and item.desc not in descriptions)
		names[item.name] = true
		descriptions[item.desc] = true
		assert(item.region == -1 if i < 48 else item.region in range(6))
		if item.region >= 0:
			region_slots[item.region][item.slot] = true
		for j in i:
			var other: Dictionary = patterns[j]
			if item.slot == other.slot and item.weapon == other.weapon and item.kind == other.kind:
				assert(item.stats != other.stats, "Identical profiles: %s / %s" % [item.name, other.name])
	assert(icons.size() == 48)
	for slots in region_slots:
		assert(slots.size() == 16)
	for i in trophies.size():
		var item: Dictionary = trophies[i]
		assert(_check(item))
		assert(item.rarity == 3 and item.trophy_id == i and item.region == i / 2)
		assert(item.name not in names and item.desc not in descriptions)
		names[item.name] = true
		descriptions[item.desc] = true
	assert(names.size() == 212)
	relics.clear()
	return true


func _starting_gear():
	var armor := [20, 10, 14, 12, 20, 10, 15, 16]
	var weapons := ["sword","bow","axe","spear","sword","bow","spear","axe"]
	for face in armor.size():
		var equipped := {}
		var protection := 0
		var weight := 0
		for item in Catalog.starter(face):
			assert(_check(item))
			assert(item.slot not in equipped)
			equipped[item.slot] = item
			protection += item.stats.get("armor", 0)
			weight += item.stats.weight
		assert(protection == armor[face] and weight >= 9 and weight <= 19)
		assert(equipped.main.weapon == weapons[face] and equipped.has("body"))
		assert(Catalog.compatible(equipped.main, equipped.get("off", {})))
	var stash := Catalog.reserve()
	assert(stash.size() in range(8,11))
	for item in stash:
		assert(_check(item))
		item.stats.weight = 999
		item.id = 999
	for item in Catalog.reserve():
		assert(_check(item))
	for weapon in ["sword","spear","bow","axe",""]:
		var main := {"weapon":weapon} if weapon else {}
		assert(Catalog.compatible(main, {}))
		assert(Catalog.compatible(main, {"kind":"quiver"}) == (weapon == "bow"))
		assert(Catalog.compatible(main, {"kind":"shield"}) == (weapon in ["sword","spear",""]))
	return true


func _merchants():
	for town in 6:
		for day in range(1, 180):
			var goods := Catalog.stock(town, day, 909)
			assert(goods.size() == 12 and goods == Catalog.stock(town, day, 909))
			assert(goods != Catalog.stock(town, day + 1, 909))
			assert(goods[0].weapon != goods[1].weapon and goods[4].rarity == 2)
			assert(Catalog.compatible(goods[0], goods[2]) or Catalog.compatible(goods[1], goods[2]))
			var seen := {}
			var local := 0
			for item in goods:
				assert(_check(item))
				assert(item.rarity < 3 and not seen.has(item.icon))
				seen[item.icon] = true
				markets[item.base_id] = true
				local += int(item.region == town)
			assert(local >= 4)
	assert(markets.size() == 200, "Only %d base patterns in circulation." % markets.size())
	return true


func _rewards():
	var previous := 0
	for threat in range(1, 6):
		var rank := 0
		for roll in 600:
			var site := roll % 5 if threat < 5 else 5
			var plain := Catalog.loot(site, threat, false, roll)
			var bonus := Catalog.loot(site, threat, true, roll)
			assert(plain.size() == (2 if threat < 3 else 3))
			assert(bonus.size() == plain.size() + 1 and bonus.slice(0, plain.size()) == plain)
			assert(bonus.back().rarity >= 1 and plain.front().rarity >= 1)
			assert(plain.front().region == site)
			assert(threat != 5 or plain.front().rarity == 3)
			assert(bonus.back().region == site)
			var slots := {}
			var trophies := 0
			for item in bonus:
				assert(_check(item))
				assert(item.slot not in slots)
				slots[item.slot] = true
				trophies += int(item.rarity == 3)
			assert(trophies <= 1)
			rank += plain[0].rarity + plain[1].rarity
		assert(rank > previous)
		previous = rank
	assert(relics.size() == 12)
	return true
