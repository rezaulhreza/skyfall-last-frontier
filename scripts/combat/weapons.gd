class_name Weapons
## Weapon and item definitions. An item in a slot is a dictionary: {id, grade, mag, n}
const DEF := {
	carbine = {name = "Vanguard Carbine", kind = "gun", ammo = "light", dmg = 23.0, rate = 0.108, mag = 30, reload = 2.0, hip = 2.4, ads = 0.45, bloom = 0.32, kick = 0.55, speed = 330.0, far = 55.0, min = 0.62, head = 1.6, auto = true, fov = 48.0, tip = Vector3(0, 0.055, -0.62), sfx = "shot_carbine"},
	shotgun = {name = "Breaker Shotgun", kind = "gun", ammo = "shells", dmg = 10.5, pellets = 9, rate = 0.86, mag = 6, reload = 2.5, hip = 4.4, ads = 3.2, bloom = 0.8, kick = 2.6, speed = 260.0, far = 12.0, min = 0.25, head = 1.35, auto = false, fov = 56.0, tip = Vector3(0, 0.05, -0.80), sfx = "shot_shotgun"},
	sniper = {name = "Longwatch Sniper", kind = "gun", ammo = "heavy", dmg = 98.0, rate = 1.35, mag = 5, reload = 2.8, hip = 5.0, ads = 0.02, bloom = 2.0, kick = 3.4, speed = 430.0, far = 400.0, min = 1.0, head = 2.0, auto = false, fov = 20.0, tip = Vector3(0, 0.05, -1.0), sfx = "shot_sniper"},
	launcher = {name = "Thunderhead RPG", kind = "gun", ammo = "rockets", dmg = 92.0, rate = 0.6, mag = 1, reload = 2.9, hip = 1.6, ads = 0.3, bloom = 1.0, kick = 3.0, speed = 38.0, far = 400.0, min = 1.0, head = 1.0, auto = false, fov = 52.0, tip = Vector3(0, 0.085, -0.75), sfx = "shot_rocket"},
	grenade = {name = "Frag Grenade", kind = "throw", stack = 5, dmg = 88.0},
	medkit = {name = "Field Medkit", kind = "use", stack = 3, time = 3.2, hp = 75},
	shieldcell = {name = "Shield Cell", kind = "use", stack = 4, time = 2.0, shield = 50},
}
const AMMO := {light = "Rifle rounds", shells = "Shells", heavy = "Sniper rounds", rockets = "Rockets"}
const AMMO_PACK := {light = 30, shells = 8, heavy = 6, rockets = 2}
const MULT := [1.0, 1.07, 1.14, 1.22, 1.32]
static func make(id: String, grade := 0, n := 1) -> Dictionary:
	var d: Dictionary = DEF[id]; return {id = id, grade = grade, mag = d.get("mag", 0), n = n}
static func roll(luck := 0) -> Dictionary:
	var r := randf() * 100.0 - luck * 9.0; var g := 4 if r < 2.0 else 3 if r < 9.0 else 2 if r < 25.0 else 1 if r < 55.0 else 0
	var k := randf(); var id := "carbine" if k < 0.42 else "shotgun" if k < 0.72 else "sniper" if k < 0.88 else "launcher"
	if id == "launcher": g = maxi(g, 1)
	return make(id, g)
static func label(it: Dictionary) -> String: return DEF[it.id].name
static func is_gun(it) -> bool: return it != null and not it.is_empty() and DEF[it.id].kind == "gun"
