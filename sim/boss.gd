class_name BossFight
extends RefCounted
## Der Boss landet ganz hinten (Sim._land) und wartet, bis alle bereit sind. Dann rennt er zum Maze.
## Der Boss raeumt auf: Alle paar Sekunden holt er sichtbar aus und stampft auf. Eigene
## Einheiten im Umkreis sterben sofort, Helden koennen vorher aus dem Kreis laufen.
## Draussen ist er gepanzert und fast unverwundbar. Erst im Maze bricht die Panzerung, und dann
## bleibt sie gebrochen, auch wenn er bis zum Ende durchkommt und von vorne beginnt. Auf dem Weg dorthin
## nimmt er sich die Stoersender zurueck, an denen er vorbeikommt.

var wait := 0.0                      # Zeit bis zum naechsten Ausholen
var windup := 0.0                    # > 0: er holt gerade aus und steht still
var at := Vector2.ZERO               # Mitte des Schlags
var cracked := false                 # Panzerung ist gebrochen
var hp_seen := 0.0                   # sein Leben nach dem letzten Takt
var shocks: Array[Dictionary] = []   # Schlaege fuer die Ansicht: at, r, dead


func begin(sim: Sim) -> void:
	wait = sim.cfg.bosskampf.schlag_alle_s * 0.5
	windup = 0.0
	cracked = false
	hp_seen = sim.boss_hp()


func tick(sim: Sim) -> void:
	var b := sim.boss()
	if b < 0: return
	var k: Dictionary = sim.cfg.bosskampf
	_retake(sim, sim.e_cx[b])
	if windup > 0.0:
		windup -= Sim.DT
		if windup <= 0.0: _slam(sim, k)
		return
	wait -= Sim.DT
	# Im Baubereich und in der DMZ sind Helden sicher, dort stampft er nicht.
	if wait > 0.0 or sim.e_cx[b] < MazeGrid.FRONT_START: return
	at = Vector2(sim.e_cx[b], sim.e_cy[b])
	if not _anyone(sim, k.radius): return
	windup = maxf(Sim.DT, k.ausholen_s)
	sim.event.emit("boss_holt_aus", {})


## Panzerung: Von allem Schaden dieses Takts kommt nur ein kleiner Teil an, egal von wem.
## Laeuft, bevor die Toten entfernt werden.
func armor(sim: Sim) -> void:
	var b := sim.boss()
	if b < 0 or cracked: return
	if sim.stage == Sim.Stage.BUILD:
		sim.e_hp[b] = hp_seen      # solange er wartet, kommt gar nichts durch
		return
	if sim.stage != Sim.Stage.BOSS: return
	if sim.e_cx[b] < MazeGrid.DMZ_X:
		cracked = true
		sim.event.emit("boss_verwundbar", {})
		return
	sim.e_hp[b] = hp_seen - maxf(0.0, hp_seen - sim.e_hp[b]) * sim.cfg.bosskampf.panzer
	hp_seen = sim.e_hp[b]


## Laeuft er an einem Stoersender vorbei, verlieren wir ihn.
func _retake(sim: Sim, x: float) -> void:
	for i: int in [0, EnemyBase.SECOND]:
		if sim.base.list[i].state == EnemyBase.OURS and x <= sim.base.list[i].mid.x + 2.0: sim.base.lose_jammer(sim, i)


func _anyone(sim: Sim, r: float) -> bool:
	for h in sim.heroes.list: if _reachable(h, r): return true
	return sim.units.nearest_own(at, r) >= 0


func _reachable(h: Heroes.Hero, r: float) -> bool:
	return h.present() and h.pos.x >= MazeGrid.FRONT_START and h.pos.distance_to(at) <= r


func _slam(sim: Sim, k: Dictionary) -> void:
	wait = k.schlag_alle_s
	var u := sim.units
	var dead := PackedVector2Array()
	for i in u.size:
		if u.hp[i] <= 0.0 or at.distance_squared_to(Vector2(u.x[i], u.y[i])) > k.radius * k.radius: continue
		u.hurt(i, u.hp[i])
		if u.hp[i] <= 0.0: dead.append(Vector2(u.x[i], u.y[i]))
	var heroes_hit := 0
	for h in sim.heroes.list:
		if not _reachable(h, k.radius): continue
		heroes_hit += 1
		sim.heroes.hurt(sim, h, Heroes.max_hp(sim, h) * k.held_anteil)
	if shocks.size() < 8: shocks.append({"at": at, "r": k.radius, "dead": dead})
	sim.event.emit("boss_schlag", {"einheiten": dead.size(), "helden": heroes_hit})
