class_name Skins
## The operative's skins (the decision log's "UNLOCKS: picking the operative's skin"): CROSS, his
## skins and the other two operatives, in the order UNLOCKS shows them, each with what unlocks it.
## Every one has CROSS's 19 joints, so his rig (SoldierRig) and every pose fit them all.

## The one everyone starts with.
const DEFAULT := "cross"

## In UNLOCKS' order: each one's id (its model's file name), its name, and its rule (the decision
## log's "The unlock rules"; none: always open). A rule's "kind":
##   "total": one of Progress's running totals (Progress.TOTALS) reaching "need";
##   "score": a run scoring over "need" in one mission;
##   "flawless": an extraction on "setting" without taking a hit;
##   "meter": BISHOP's: caught, the debrief left open (MeterCall);
##   "top": an extraction from mission "mission" on "setting" at No. 1 on its board.
## "how": the line UNLOCKS shows under a locked one (strings.csv). "old": the mission and setting that
## opened it in the first pass, so a save from then keeps it.
const LIST := [
	{"id": "cross", "name": "CROSS"},
	{"id": "shadow", "name": "SHADOW", "old": [1, "easy"],
			"rule": {"kind": "total", "stat": "quiet", "need": 10, "how": "UNLOCKS_HOW_QUIET"}},
	{"id": "casual", "name": "CASUAL", "old": [1, "medium"],
			"rule": {"kind": "total", "stat": "extracted", "need": 25, "how": "UNLOCKS_HOW_EXTRACT"}},
	{"id": "tropical", "name": "TROPICAL", "old": [1, "hard"],
			"rule": {"kind": "score", "need": 123456, "how": "UNLOCKS_HOW_SCORE"}},
	{"id": "midnight", "name": "MIDNIGHT",
			"rule": {"kind": "total", "stat": "alarms_stopped", "need": 50, "how": "UNLOCKS_HOW_ALARMS"}},
	{"id": "silent", "name": "SILENT",
			"rule": {"kind": "flawless", "setting": "hard", "how": "UNLOCKS_HOW_FLAWLESS"}},
	{"id": "rebel", "name": "REBEL",
			"rule": {"kind": "total", "stat": "downed", "need": 500, "how": "UNLOCKS_HOW_DOWN"}},
	{"id": "future", "name": "FUTURE",
			"rule": {"kind": "score", "need": 250000, "how": "UNLOCKS_HOW_SCORE"}},
	{"id": "jungle", "name": "JUNGLE",
			"rule": {"kind": "total", "stat": "metres", "need": 42195, "how": "UNLOCKS_HOW_METRES"}},
	{"id": "street", "name": "STREET",
			"rule": {"kind": "total", "stat": "played", "need": 100, "how": "UNLOCKS_HOW_PLAYED"}},
	{"id": "bishop", "name": "BISHOP",
			"rule": {"kind": "meter", "how": "UNLOCKS_HOW_METER"}},
	{"id": "vesper", "name": "VESPER",
			"rule": {"kind": "top", "mission": 8, "setting": "hard", "how": "UNLOCKS_HOW_TOP"}},
]

## The other operatives (their own models, in game/player); the rest are CROSS's skins (game/player/skins).
const OPERATIVES := ["bishop", "vesper"]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in LIST:
		out.append(String(s["id"]))
	return out


static func has(id: String) -> bool:
	return ids().has(id)


static func index_of(id: String) -> int:
	return maxi(0, ids().find(id))


static func info(id: String) -> Dictionary:
	return LIST[index_of(id)]


## Its rule (LIST), or {} when it's always open.
static func rule_of(id: String) -> Dictionary:
	return info(id).get("rule", {})


## Its model's file and its settings file (the goggles' lenses, Street's ribbons).
static func model_path(id: String) -> String:
	if id == DEFAULT:
		return SoldierRig.MODEL.resource_path
	return "res://game/player/%s%s.glb" % ["" if OPERATIVES.has(id) else "skins/", id]


static func lens_path(id: String) -> String:
	if id == DEFAULT:
		return SoldierRig.LENS_FILE
	return model_path(id).get_basename() + ".json"


## The rig for it, as the player wears it (named CROSS whoever it is: he's the one running).
static func make_rig(id: String) -> SoldierRig:
	if not has(id) or id == DEFAULT:
		return SoldierRig.new()
	return SoldierRig.new(load(model_path(id)) as PackedScene, lens_path(id), "CROSS")
