extends RefCounted
## The war is paused while the player compares both sets of orders.
const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")
const Combat = preload("res://combat.gd")
const Encounters = preload("res://encounters.gd")
const BANNERS = preload("res://art/encounter_banners.png")
const TINTS := [Color("ffa18a"),Color("8acfff"),Color("ffd983")]
const INKS := [Color("8b3628"),Color("29527c"),Color("895b21")]

static func render(h):
	var ui = h.ui
	var options:Array = ui.field_options
	var pick:int = ui.field_side
	var op:Dictionary = options[maxi(0,pick)]
	var blocked:String = h.g.Service.field_block(h.g,op)
	var ambush:bool = ui.atlas.caught and op.enemy_kind in ["army","mercenary"]
	var bonus_pay:int = h.g.Service.victory_bonus(h.g,op)
	var job:Dictionary = h.g.Contracts.for_battle(h.g,op) if pick>=0 and not blocked else {}
	var signed_job:bool = job and job.accepted
	var single:bool = options.size()==1
	var siege:bool = op.mode=="siege"
	var row := 3 if siege else 2
	if "caravan" in [op.enemy_kind,op.ally_kind]: row = 1
	elif single and op.enemy_kind=="bandit": row = 0
	var box := Rect2(232,66,1136,768)
	h._box(box,false)
	var art := Rect2(239,73,1122,186)
	h.draw_texture_rect_region(BANNERS,art,Rect2(0,row*256+3,1536,250))
	h.grad(art,Color("0e101186"),Color.TRANSPARENT,true)
	h.grad(Rect2(239,130,1122,129),Color.TRANSPARENT,Color("0c0e10f8"))
	var heading:String = "Siege of "+War.NAMES[op.site] if siege else op.name
	var state:String = "FIELD BATTLE" if op.mode=="clash" else ("ON THE ROAD" if single else "AT THE GATES")
	if siege: state += "   ·   %d%%"%h.g.war.sieges[op.site].progress
	if op.mode=="clash": state += "   ·   %d H LEFT"%War.party(h.g.war,op.target).fight
	if ambush:
		state = "ENEMY PATROL   ·   INTERCEPTED"
		heading = "Stopped by "+op.enemy_name
	h.tx(state,277,191,15,h.GOLD,h.small,700,h.L,true)
	h.tx(heading,275,239,41,h.PALE,h.title,1005,h.L,true)
	h.button(Rect2(1301,91,44,44),"back","","close",false,true,"Back to the map  [Esc]")
	h.rule(239,259,1122,true)
	var prompt := "Stand and fight or evade" if ambush else ("Review the attack" if single else "Choose a side")
	h.tx(prompt,277,303,25,h.PALE,h.title,424)
	var proximity:String = "In reach" if ui.field_time==0 else ("Forced march   ·   ~%d h"%ui.field_time if ui.field_time>0 else "Out of reach")
	h.tx("%s    ·    %d h in battle"%[proximity, Field.HOURS],798,302,19,h.GOLD,h.strong,525,h.R)
	for side in 2:
		_side(h,side,options[0] if single else options[side],single)
	h.icon("battle",800,397,29)
	h.rule(277,485,1046,true)
	if pick<0:
		h.tx("Your orders",277,532,25,h.PALE,h.title)
		var prompt_text := "Choose either banner to see your objective, pay and the effect on your standing. Your allies will act after your turn."
		if blocked: prompt_text = "Both armies are fighting against your employer. You cannot support either side."
		h.para(prompt_text,277,573,985,22,h.TEXT,h.body,1.32)
		h.tx("You command the Grey Wolves. Gold rings mark allied troops.",277,656,20,h.MINT,h.strong,1000)
	else:
		h.tx("OBJECTIVE",278,523,14,h.GOLD,h.small)
		h.tx(Field.DIFFICULTY[op.difficulty-1],1026,524,19,h.CORAL if op.difficulty>2 else h.GOLD,h.strong,295,h.R)
		h.tx(Combat.field_objective(op),277,560,24,h.PALE,h.title,1046)
		var consequence := "Your allies fight after your turn. Their casualties carry over to the map."
		if siege:
			if op.assault:
				consequence = "Victory gives %s to %s."%[War.NAMES[op.site],Field.faction(op.ally_faction)]
			else:
				consequence = "Victory lifts the siege. Defeat lets %s take the city."%Field.faction(op.enemy_faction)
			if op.site==5 and not h.g.war.freed: consequence = "You can decide the battle for the walls. Only the Wolfscar contract frees the prisoners."
		elif single:
			consequence = "Victory scatters the company. Defeat or retreat still costs morale."
			if op.enemy_kind=="caravan": consequence = "Raiding merchants costs 5 morale, even if you win. The caravan loses its cargo on defeat."
			elif op.enemy_kind=="bandit": consequence = "Victory scatters the band. The first time a Wolf falls, they gain a scar. The next fall is fatal."
			elif op.enemy_kind=="army": consequence = "Victory routs the army and leaves its faction short of troops."
			if h.g.contacts.support==op.enemy_name: consequence = "You forfeit their hired support by attacking them."
		h.tx(consequence,277,595,20,h.TEXT,h.body,1046)
		var prize := "%d gold"%[op.reward+bonus_pay+(25 if 11 in h.g.strategy.pacts else 0)+(job.gold if signed_job else 0)]
		var fame:int = op.fame+(job.fame if signed_job else 0)
		if fame: prize += "   ·   %d renown"%fame
		if op.rations: prize += "   ·   %d rations"%op.rations
		h.tx("VICTORY",277,638,14,h.GOLD,h.small)
		h.tx(prize+"   ·   Gear",277,669,20,h.MINT,h.strong,450)
		h.line(746,621,746,677,h.EDGE)
		h.tx("STANDING & MORALE",772,638,14,h.GOLD,h.small)
		h.tx(Field.field_standing(h.g,op),772,669,20,h.TEXT,h.strong,551)
	if blocked and pick>=0:
		h.tx("Contract restriction",486,524,17,h.CORAL,h.strong,535,h.C)
	elif bonus_pay and not job and pick>=0:
		h.tx("Service bonus   ·   +%d gold included"%bonus_pay,486,524,17,h.MINT,h.strong,535,h.C)
	if job:
		var bonus := "+%d gold  ·  +%d renown"%[job.gold,job.fame]
		if signed_job:
			h.tx("Signed   ·   "+bonus+" included",486,524,17,h.MINT,h.strong,535,h.C)
		else:
			h.button(Rect2(507,498,478,39),"writ_brief/%d"%job.id,"Accept contract   ·   "+bonus,"quill",false,true,job.reason,17)
	h.rule(277,695,1046)
	var note := "Fighting stops your march. Wages and rations are due at midnight."
	if ui.field_time>0:
		note = "March into reach and pause. You can review your orders again before fighting."
		if op.mode=="clash" and ui.field_time>=War.party(h.g.war,op.target).fight:
			note = "You cannot reach this battle before it ends. Try a closer clash."
		elif single: note = "Pursue at a forced march and pause when in reach. A moving target may get away."
		elif siege: note = "March at full speed. The siege may end before you reach the walls."
	elif ui.field_time<0: note = "No route to this encounter is available."
	elif pick>=0 and not single: note = "Allies act after your turn. Look for gold rings beneath their feet."
	var track:bool = signed_job and job.kind=="hunt" and op.mode=="clash" and ui.field_time>=War.party(h.g.war,op.target).fight
	if track: note = "You will miss this clash. Track the band in case it survives."
	if blocked: note = blocked if pick>=0 else "You can review the banners, but your employer forbids joining either side."
	if ambush: note = "Slipping away costs 4 morale and deters enemy patrols for 12 hours." if h.g.morale>4 else "You need at least 5 morale to slip away."
	h.tx(note,277,725,18,h.CORAL if blocked else h.MUTED,h.strong,1046)
	if ambush:
		h.button(Rect2(277,747,316,58),"withdraw","Slip away   ·   −4 morale","move",false,h.g.morale>4,note,20)
	else:
		h.button(Rect2(277,747,274,58),"back","Back to map","",false,true,"Leave without committing.",21)
	var go:bool = ui.field_time!=0
	var enabled:bool = (ui.field_time>0 and not (op.mode=="clash" and ui.field_time>=War.party(h.g.war,op.target).fight)) if go else pick>=0
	var label := "Intercept party" if single else ("March to siege" if siege else "March to battle")
	if not go:
		label = "Fight battle" if single else ("Choose a side above" if pick<0 else "Fight for "+op.ally_name)
	if blocked:
		h.button(Rect2(639,747,684,58),"deploy","Barred by contract","lock",false,false,blocked,22)
		return
	if track:
		h.button(Rect2(639,747,684,58),"track_band","Track "+op.enemy_name,"move",true,true,"Follow the band at normal pace.",22)
		return
	h.button(Rect2(639,747,684,58),"approach" if go else "deploy",label,"move" if go else "battle",true,enabled,"",22)

static func _side(h,side:int,op:Dictionary,single:bool):
	var ours := single and side==0
	var name_text:String = ("The Grey Wolves" if ours else op.enemy_name) if single else op.ally_name
	var faction:int = (-1 if ours else op.enemy_faction) if single else op.ally_faction
	var kind:String = ("wolves" if ours else op.enemy_kind) if single else op.ally_kind
	var strength:int = (Encounters.strength(h.g) if ours else op.enemy_strength) if single else op.ally_strength
	var color:Color = INKS[faction] if faction>=0 else (Color("20524d") if ours else Color("4a3931"))
	var tint:Color = TINTS[faction] if faction>=0 else (h.MINT if ours else h.MUTED)
	var x := 277+548*side
	var r := Rect2(x,325,498,142)
	var chosen:bool = h.ui.field_side==side
	var hover:bool = not single and h.hot(r,"side/%d"%side,"Stand with "+name_text)
	h.panel(r,Color("34362f"),Color("151918"))
	h.grad(r,Color(color,0.75 if chosen or hover else 0.5),Color.TRANSPARENT,true)
	h.frame(r,h.GOLD if chosen or hover else h.BRASS,chosen)
	var tag := "YOUR COMPANY" if ours else ("OPPOSITION" if single else "SUPPORT")
	if op.mode=="siege": tag = "JOIN ATTACKERS" if op.assault else "JOIN DEFENDERS"
	if not single and chosen: tag = "YOUR ALLIES"
	var barred:bool = not single and not h.g.Service.field_block(h.g,op).is_empty()
	if barred: tag = "BARRED BY CONTRACT"
	if single and not ours and faction>=0: tag = h.g.Service.status(h.g,faction).to_upper()
	if not single:
		h.draw_circle(Vector2(x+467,350),10,h.INK)
		h.draw_arc(Vector2(x+467,350),10,0,TAU,32,h.GOLD,1.6,true)
		if chosen: h.draw_circle(Vector2(x+467,350),6,h.GOLD,true,-1,true)
	h.tx(tag,x+142,355,14,h.CORAL if barred else (h.GOLD if chosen or hover else h.PALE),h.small,314)
	h.tx(name_text,x+141,391,26,h.PALE,h.title,342)
	h.tx("Mercenary company" if ours else Field.faction(faction)+"   ·   "+Field.TROOPS[kind],x+142,419,17,tint,h.strong,336)
	h.tx("%d strength"%strength,x+142,446,18,h.TEXT,h.strong,324)
	if kind=="garrison":
		var src := Rect2(384*(op.site%4)+2,256*(op.site/4)+2,380,252)
		h.draw_texture_rect_region(h.ui.atlas.TOWNS,Rect2(x+6,351,129,90),src)
	else:
		var idx:int = {"wolves":3,"bandit":5,"army":faction,"caravan":6,"mercenary":4}[kind]
		var src:Rect2 = h.ui.atlas.CUTS[idx]
		var size := src.size*119.0/maxf(src.size.x,src.size.y)
		var rect := Rect2(Vector2(x+70,396)-size/2,size)
		if side==1: rect.size.x *= -1
		h.draw_texture_rect_region(h.ui.atlas.RIDERS,rect,src)
