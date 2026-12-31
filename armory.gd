extends RefCounted
## Ironbound equipment rules. Campaign owns all IDs, gold and physical items.
## An equipment preview is a copy. Only the campaign commits a validated plan.
const Catalog = preload("res://catalog.gd")
const Progression = preload("res://progression.gd")
const STATS := ["armor", "skill", "defense", "power", "morale", "weight", "ward", "crit", "piercing", "mend"]
const BASE := ["armor", "skill", "defense", "power", "morale"]
# Indexed by settlement. Four pieces grant both bonuses, once each.
const SETS := [
	{"name":"Stoneford Watch", "two":{"defense":2}, "four":{"ward":1}},
	{"name":"Iron Crag Smiths", "two":{"armor":3}, "four":{"power":2}},
	{"name":"Brookstead Scouts", "two":{"skill":3}, "four":{"crit":6}},
	{"name":"Grey Abbey Wardens", "two":{"morale":6}, "four":{"mend":1}},
	{"name":"Brinehaven Raiders", "two":{"piercing":6}, "four":{"skill":2,"power":1}},
	{"name":"Wolfscar Guard", "two":{"defense":2}, "four":{"crit":4,"power":1}},
]
const DERIVED := [
	"weapon", "weapon_name", "weapon_level", "armor_level", "armor", "skill", "defense",
	"power", "morale", "weight", "ward", "crit", "piercing", "total_piercing", "mend", "max_ap",
	"set_counts", "set_bonus",
]


static func improve(item: Dictionary) -> void:
	# The bonus belongs to the item. Its owner may change between upgrades.
	var stat := "power" if item.slot == "main" else "armor"
	item.stats[stat] = item.stats.get(stat, 0) + (2 if stat == "power" else 5)
	item.level += 1


static func _bonuses(gear: Dictionary) -> Dictionary:
	var total := {}
	for stat in STATS:
		total[stat] = 0
	for item in gear.values():
		for stat in item.stats:
			total[stat] += item.stats[stat]
	return total


static func _set_bonuses(s: Dictionary) -> void:
	s.set_counts = [0, 0, 0, 0, 0, 0]
	s.set_bonus = {}
	for item in s.gear.values():
		var region: int = item.region
		if region >= 0:
			s.set_counts[region] += 1
	for region in SETS.size():
		var count: int = s.set_counts[region]
		if count < 2:
			continue
		var tiers := [SETS[region].two]
		if count >= 4:
			tiers.append(SETS[region].four)
		for tier in tiers:
			for stat in tier:
				s.set_bonus[stat] = s.set_bonus.get(stat, 0) + tier[stat]


## Start from the historical total and subtract the starting kit exactly once.
## This preserves rank, training, banners and story bonuses on older campaigns.
static func outfit(s: Dictionary, morale: int, spirit: int) -> void:
	s.gear = {}
	for item in Catalog.starter(s.portrait).duplicate(true):
		s.gear[item.slot] = item
		var rank: int = {"main":s.weapon_level, "body":s.armor_level}.get(item.slot, 1)
		for tier in range(1, rank):
			improve(item)
	var original := _bonuses(s.gear)
	s.base = {}
	for stat in BASE:
		s.base[stat] = (spirit if stat == "morale" else s[stat]) - original[stat]
	refresh(s, morale)


## HP and acquired traits belong to the warrior. Equipment never heals a wound.
static func refresh(s: Dictionary, morale: int) -> void:
	var bonus := _bonuses(s.gear)
	_set_bonuses(s)
	for stat in s.set_bonus:
		bonus[stat] += s.set_bonus[stat]
	var main: Dictionary = s.gear.get("main", {})
	s.weapon = main.get("weapon", "dagger")
	Progression.apply(s, bonus)
	s.weapon_name = main.get("name", "Belt knife")
	s.weapon_level = main.get("level", 0)
	s.armor_level = s.gear.get("body", {}).get("level", 0)
	s.armor = maxi(0, s.base.armor + bonus.armor)
	s.skill = s.base.skill + bonus.skill
	s.defense = s.base.defense + bonus.defense
	s.power = s.base.power + bonus.power
	s.morale = clampi(morale + s.base.morale + bonus.morale, 0, 100)
	s.weight = maxi(0, bonus.weight)
	s.max_ap = 4 if s.weight > 35 else (5 if s.weight > 25 else 6)
	s.crit = clampi(bonus.crit, 0, 40)
	s.piercing = clampi(bonus.piercing, 0, 60)
	s.total_piercing = mini(100, s.piercing + (50 if "pierce" in s.traits else 0))
	s.ward = clampi(bonus.ward, 0, 3)
	s.mend = clampi(bonus.mend, 0, 3)


static func _remove(s: Dictionary, slot: String, displaced: Array) -> void:
	if not s.gear.has(slot):
		return
	displaced.append(s.gear[slot])
	s.gear.erase(slot)


static func _clear_offhand(s: Dictionary, displaced: Array) -> void:
	if not Catalog.compatible(s.gear.get("main", {}), s.gear.get("off", {})):
		_remove(s, "off", displaced)


static func denied(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "after":{}, "source_after":{}, "returned":[]}


## Transfer the selected item without swapping the displaced items back onto
## the donor. Both warriors may lose an incompatible offhand in the same move.
static func preview(wearer: Dictionary, donor: Dictionary, item: Dictionary, remove_slot: String, morale: int) -> Dictionary:
	if wearer.is_empty():
		return denied("Choose a living warrior.")
	if wearer.id == donor.get("id", -1):
		return denied("Already equipped.")
	if item.is_empty() and not wearer.gear.has(remove_slot):
		return denied("Nothing equipped in that slot.")
	var after := wearer.duplicate(true)
	var source_after := donor.duplicate(true)
	var displaced := []
	if item.is_empty():
		_remove(after, remove_slot, displaced)
	else:
		if item.slot == "off" and not Catalog.compatible(after.gear.get("main", {}), item):
			return denied("Equip a bow first." if item.kind == "quiver" else "A shield requires a sword, spear or belt knife.")
		if not source_after.is_empty():
			source_after.gear.erase(item.slot)
			_clear_offhand(source_after, displaced)
			refresh(source_after, morale)
		_remove(after, item.slot, displaced)
		after.gear[item.slot] = item.duplicate(true)
	_clear_offhand(after, displaced)
	refresh(after, morale)
	return {"ok":true, "reason":"", "after":after, "source_after":source_after, "returned":displaced}


static func valid_item(item: Variant, seen: Dictionary, next_id: int) -> bool:
	if not item is Dictionary:
		return false
	for field in ["id", "level", "price", "rarity", "icon", "base_id", "region", "trophy_id"]:
		if not item.get(field) is int:
			return false
	for field in ["name", "slot", "desc", "weapon", "kind"]:
		if not item.get(field) is String:
			return false
	if item.id <= 0 or item.id >= next_id or seen.has(item.id):
		return false
	if item.slot not in Catalog.SLOTS or item.name.is_empty() or item.price < 1:
		return false
	if item.icon < 0 or item.icon >= 48 or item.rarity < 0 or item.rarity > 3:
		return false
	if item.base_id < 0 or item.base_id >= Catalog.GEAR.size():
		return false
	if item.trophy_id < -1 or item.trophy_id >= Catalog.TROPHIES.size() * 2:
		return false
	if item.level not in [1,2,3] or (item.level > 1 and item.slot not in ["main","body"]):
		return false
	var pattern := Catalog._item(item.base_id)
	for field in ["slot", "icon", "weapon", "kind"]:
		if item[field] != pattern[field]:
			return false
	if item.trophy_id >= 0:
		if item.region != item.trophy_id / 2 or item.rarity != 3:
			return false
		if Catalog.TROPHIES[item.region][item.trophy_id % 2][0] != item.base_id:
			return false
	elif item.region != pattern.region or item.rarity == 3:
		return false
	if not item.get("stats") is Dictionary:
		return false
	for stat in item.stats:
		if stat not in STATS or not item.stats[stat] is int or item.stats[stat] < -100 or item.stats[stat] > 100:
			return false
	seen[item.id] = true
	return true


static func _recorded(item: Dictionary, data: Dictionary) -> bool:
	return data.discovered.has(item.base_id) and (item.trophy_id < 0 or data.trophies.has(item.trophy_id))


## Every physical item occurs exactly once. Recent loot is only a list of IDs.
static func valid_inventory(data: Dictionary) -> bool:
	if data.next_item_id < 1:
		return false
	for key in data.discovered:
		if not key is int or key < 0 or key >= Catalog.GEAR.size() or not data.discovered[key] is bool or not data.discovered[key]:
			return false
	for key in data.trophies:
		if not key is int or key < 0 or key >= Catalog.TROPHIES.size() * 2 or not data.trophies[key] is bool or not data.trophies[key]:
			return false
	var seen := {}
	for item in data.stash:
		if not valid_item(item, seen, data.next_item_id):
			return false
		if not _recorded(item, data):
			return false
	for s in data.roster + data.fallen:
		if not s.get("base") is Dictionary or not s.get("gear") is Dictionary:
			return false
		for stat in BASE:
			if not s.base.get(stat) is int:
				return false
		for slot in s.gear:
			var item = s.gear[slot]
			if not valid_item(item, seen, data.next_item_id) or item.slot != slot:
				return false
			if not _recorded(item, data):
				return false
		if s.hp == 0:
			if not s.gear.is_empty():
				return false
			continue
		if not Catalog.compatible(s.gear.get("main", {}), s.gear.get("off", {})):
			return false
		var rebuilt: Dictionary = s.duplicate(true)
		refresh(rebuilt, data.morale)
		for stat in DERIVED:
			if typeof(s.get(stat)) != typeof(rebuilt[stat]) or s[stat] != rebuilt[stat]:
				return false
	var listed := {}
	for id in data.last_loot:
		if not id is int or not seen.has(id) or listed.has(id):
			return false
		listed[id] = true
	for item in data.shop:
		if not valid_item(item, seen, data.next_item_id):
			return false
	return true
