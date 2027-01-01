class_name GameLog
extends RefCounted
## Schreibt den Spielverlauf als eine JSON-Zeile je Eintrag.

const DIR := "user://protokolle"
var file: FileAccess
var sim: Sim
var next_snapshot := 10.0
var tick_ms := 0.0       # laengster Rechentakt seit dem letzten Stand
var start_ms := Time.get_ticks_msec()
var me := 0             # wessen Held und Konto im Protokoll stehen


func _init(s: Sim, player := 0) -> void:
	sim = s
	me = player
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	file = FileAccess.open("%s/spiel_%s%s.jsonl" % [DIR, stamp, "_p%d" % (me + 1) if sim.eco.list.size() > 1 else ""], FileAccess.WRITE)
	sim.event.connect(_on_event)
	_write("start", {"werte": sim.cfg, "spieler": sim.eco.list.size(), "ich": me})


## Der Host hat einen neuen Stand geschickt, das Protokoll laeuft weiter.
func follow(s: Sim) -> void:
	sim = s
	sim.event.connect(_on_event)
	_write("abgleich", {})


func update() -> void:
	if sim.time < next_snapshot: return
	next_snapshot += 10.0
	_write("stand", {
		"gold": roundi(sim.eco.list[me].gold), "kerne": sim.eco.list[me].kerne, "tuerme": _towers(), "gegner": sim.count, "getoetet": sim.kills,
		"bauteile": sim.parts.size(), "bauwert": sim.part_value,
		"laufweg": sim.grid.route_length(),
		"tiefste_etappe": sim.deepest / 100, "tiefe_m": sim.deepest % 100,
		"leaks": sim.leaks, "held": {"level": sim.heroes.list[me].level, "leben": roundi(sim.heroes.list[me].hp), "tode": sim.heroes.list[me].deaths,
			"schaden": roundi(sim.heroes.list[me].kills_dmg), "erlitten": roundi(sim.heroes.list[me].lost_hp), "angreifer": sim.heroes.list[me].attackers, "angedockt": sim.heroes.list[me].state == Heroes.State.DOCKED},
		"rolle": sim.eco.list[me].role, "karten": sim.eco.list[me].cards, "arbeiter": sim.eco.workers(sim, me), "schulden": roundi(sim.eco.list[me].debt),
		"gold_gegner": roundi(sim.eco.list[me].from_kills), "gold_arbeiter": roundi(sim.eco.list[me].from_workers),
		"akt": sim.act, "phase": Sim.Stage.keys()[sim.stage], "akt_zeit": roundi(sim.act_time), "gebaeude": sim.base.standing(), "boss_leben": roundi(sim.boss_hp()),
		"stoersender": [sim.base.list[0].state == EnemyBase.OURS, sim.base.list[EnemyBase.SECOND].state == EnemyBase.OURS], "produktion": sim.producing, "gegner_staerke": snappedf(sim.life_power(), 0.01), "upgrades": sim.eco.list[me].levels, "synergien": sim.eco.list[me].synergien, "front": snappedf(sim.units.progress(), 0.01),
		"einheiten": sim.units.alive, "einheiten_gespawnt": sim.units.spawned, "einheiten_gefallen": sim.units.fallen,
		"echtzeit_s": (Time.get_ticks_msec() - start_ms) / 1000.0,
		"takt_ms": snappedf(tick_ms, 0.1), "fps": Engine.get_frames_per_second()})
	sim.deepest = 0
	tick_ms = 0.0


## Anzahl je Bauteil, vom ganzen Team
func _towers() -> Dictionary:
	var out := {}
	for c: Vector2i in sim.parts: out[sim.parts[c].kind] = out.get(sim.parts[c].kind, 0) + 1
	return out


func _on_event(kind: String, data: Dictionary) -> void:
	_write(kind, data)


func _write(kind: String, data: Dictionary) -> void:
	if file == null: return
	var row := {"t": snappedf(sim.time, 0.05), "art": kind}
	for k: String in data:
		row[k] = [data[k].x, data[k].y] if data[k] is Vector2i else data[k]
	file.store_line(JSON.stringify(row))
	file.flush()
