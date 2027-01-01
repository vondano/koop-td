class_name Sim
extends RefCounted
## Zentrale Spiellogik mit festem Takt. Kennt keine Grafik und keine Eingabegeraete.
## Alles, was ein Spieler tut, kommt als Befehl ueber submit(). Im Mehrspieler rechnet jeder PC
## dieselbe Simulation: gleiche Befehle im gleichen Takt ergeben denselben Stand.

const DT := 1.0 / 20.0
const GAVE_UP := 255
const TURN := 0.3               # so schnell schwenken frei laufende Einheiten ein
enum { TO_WP, TO_GOAL }
enum Stage { PLAY, WARN, BOSS, CARDS, BUILD }     # BUILD = der Boss ist gelandet und wartet, bis alle bereit sind
const LANDING := Vector2i(234, 50)  # hier schlaegt der Boss auf, ganz hinten in der zerstoerten Base
const DOCK_RULE := "Die Heldentürme bleiben stehen"
const F_FOR_PHASE: Array[int] = [MazeGrid.F_WP, MazeGrid.F_GOAL]

signal event(kind: String, data: Dictionary)

var cfg: Dictionary
var grid := MazeGrid.new()
var rng := RandomNumberGenerator.new()
var time := 0.0
var ticks := 0
var eco: Economy = Economy.new()
var gold: float:                    # Konto des ersten Spielers
	get: return eco.list[0].gold
	set(v): eco.list[0].gold = v
var kills := 0
var leaks := 0                      # Gegner, die bis ans Ende durchgekommen sind
var lost := false
var won := false
var act := 1
var act_time := 0.0
var act_adapt := 1.0                # Anpassung an die Staerke des Teams, 0,85 bis 1,15
var stage := Stage.PLAY
var stage_left := 0.0               # Warnzeit bis zum Boss
var paused := false
var speeds := PackedByteArray()     # gewuenschtes Spieltempo je Spieler, 1 bis 4
var halting: Array[int] = []        # wer gerade das Menue offen hat, so lange steht die Zeit
var shrink_at := -1.0               # ab dann passt sich das Spiel an ein kleineres Team an
var commands: Array[Dictionary] = []

# Gegner als parallele Felder, damit grosse Mengen schnell bleiben.
var count := 0
var next_id := 1
var e_id := PackedInt32Array()
var e_type := PackedByteArray()
var e_hp := PackedFloat32Array()
var e_max := PackedFloat32Array()
var e_speed := PackedFloat32Array()
var e_phase := PackedByteArray()
var e_x := PackedInt32Array()
var e_y := PackedInt32Array()
var e_dir := PackedByteArray()      # Schritt, der gerade laeuft (4 = steht)
var e_t := PackedFloat32Array()     # Fortschritt im Schritt 0..1
var e_from := PackedByteArray()     # Richtung, aus der er ins Feld kam (4 = aus dem Stand)
var e_ox := PackedFloat32Array()    # fester Versatz im Feld, nur Optik
var e_oy := PackedFloat32Array()
var e_px := PackedFloat32Array()    # Position im letzten Takt
var e_py := PackedFloat32Array()
var e_cx := PackedFloat32Array()    # Position jetzt
var e_cy := PackedFloat32Array()
var e_entry := PackedInt32Array()   # laufende Nummer beim Betreten der Maze-Zone, 0 = nicht drin
var e_pow := PackedFloat32Array()   # Schadensfaktor vom Erscheinen
var e_elite := PackedByteArray()    # 1 = aus einem staerkeren Spawner, mehr Leben und Schaden
var e_foe := PackedInt32Array()     # angegriffene eigene Einheit, -1 = keine
var e_best := PackedFloat32Array()  # kleinster Abstand zum Helden waehrend der Verfolgung
var e_chase := PackedFloat32Array() # so lange kommt er dem Helden nicht mehr naeher (s)
var e_rest := PackedFloat32Array()  # bis zu diesem Zeitpunkt ignoriert er Helden
var e_guard := PackedByteArray()    # bewacht Stoersender 1 oder 2, 0 = laeuft normal
var e_aggro := PackedByteArray()    # Held, den dieser Gegner angreift, plus 1. 0 = keiner, GAVE_UP = laesst sich nicht mehr locken

# Ausserhalb des Mazes (x >= ZONE_X) laufen Gegner frei. e_x und e_y sind dort nur das
# Feld unter ihnen, e_dir ist immer 4.
var e_vx := PackedFloat32Array()    # Geschwindigkeit jetzt (m/s)
var e_vy := PackedFloat32Array()
var e_wx := PackedFloat32Array()    # gewollte Geschwindigkeit
var e_wy := PackedFloat32Array()
var e_flank := PackedFloat32Array() # weicht so lange seitlich aus (s), Vorzeichen = Seite
var e_still := PackedByteArray()    # 1 = steht und kaempft

# Zustaende durch Tuerme, siehe tuerme.gd. Zeiten sind Zeitpunkte, bis zu denen es gilt.
var e_stop := PackedFloat32Array()  # steht still (betaeubt, eingefroren, festgehalten)
var e_ice := PackedFloat32Array()   # eingefroren, Teil von e_stop, fuer die Ansicht
var e_air := PackedFloat32Array()   # fliegt nach einer Explosion durch die Luft, nur Optik
var e_burn := PackedFloat32Array()  # Brandschaden je Sekunde
var e_burn_by := PackedInt32Array()  # Spieler, dessen Brand gerade zaehlt
var e_burn_end := PackedFloat32Array()
var e_chill := PackedFloat32Array() # Kryowaechter: so viel langsamer laeuft und kaempft er (0,25 = 25 %)
var e_chill_end := PackedFloat32Array()
var e_weak := PackedFloat32Array()  # Supporter: so viel mehr Schaden nimmt er (0,3 = 30 %)
var e_weak_end := PackedFloat32Array()
var e_stuns := PackedByteArray()    # so oft schon betaeubt und eingefroren, haelt immer kuerzer
var e_frosts := PackedByteArray()
var e_shoves := PackedByteArray()   # so oft schon weggestossen, jeder Stoss ist schwaecher
var e_under := PackedByteArray()    # 1 = eingegraben, weder zu sehen noch zu treffen
var e_off := PackedByteArray()      # 1 = steht neben seinem Laufweg: k = Abstand jetzt, g = gewollt
var e_kx := PackedFloat32Array()
var e_ky := PackedFloat32Array()
var e_gx := PackedFloat32Array()
var e_gy := PackedFloat32Array()
var e_jump := PackedFloat32Array()  # Springer: so lange ist er im Sprung (Zeitpunkt der Landung)
var e_troop := PackedInt32Array()   # Trupp in der Angriffsphase, 0 = keiner, siehe marsch.gd
var e_depth := PackedFloat32Array() # Platz im Trupp: so weit hinter der vordersten Reihe
var e_lane := PackedFloat32Array()  # und auf dieser Hoehe der Lane

var type_keys: Array = []
var types: Array = []
var stream: Array[int] = []         # Gegnerarten im normalen Strom
var boss_type := -1
var special := PackedByteArray()    # je Gegnerart 1 = Mini-Boss oder Teil davon, siehe minibosse.gd

var queue := BauQueue.new()          # vorgemerkte Bauteile

# Feld -> {kind, paid, cool, leaving, player, spawn, ziel, dir, hold}
var parts := {}
var shooters: Array[Vector2i] = []   # Tuerme und Fallen, die etwas tun
var producers: Array[Vector2i] = []  # Tuerme, die nach dem Upgrade Einheiten spawnen
var parts_version := 0
var part_value := 0.0

var heroes := Heroes.new()
var selecting := false              # vor der Runde: alle waehlen noch ihren Helden, die Zeit steht
var anchored := false               # ausserhalb der Angriffsphase bleiben die Helden in ihren Tuermen
var units: Units
var crowd := Crowd.new()
var base := EnemyBase.new()
var fight := BossFight.new()
var minis := MiniBosse.new()
var march := Marsch.new()
var wave_timer := 0.0                # naechster Schub eigener Einheiten in (s)
var wave_kinds := PackedInt32Array() # fertige Einheiten, die auf den Schub warten: Nummer in units.sources
var wave_players := PackedInt32Array() # und Besitzer
var act_end := 0.0                   # Staerke beim Tod des Bosses, fuer act_floor
var act_floor := 0.0                 # Staerke am Ende des letzten Akts, darunter beginnt keiner
var maze_waves := 0                  # Wellen der Maze-Phase in diesem Akt, jede ist groesser
var front_time := 0.0                # so lange laufen in diesem Akt schon eigene Einheiten (s)
var producing := false              # Einheiten-Upgrade: die Tuerme spawnen eigene Einheiten
var waiting := false                # Anfang der Runde: Es kommt noch niemand, bis alle bereit sind
var began := 0.0                    # Zeitpunkt, zu dem es losging. Davor zaehlt die Spieluhr nicht
var clearing := false               # gerade fegt die Explosion zu Beginn der Angriffsphase das Maze leer
var clear_kern := false             # sie hat schon einen Kern gebracht, mehr gibt es nicht
var focus := PackedInt32Array()     # je Spieler: Nummer des Gegners, auf den alle seine Tuerme zielen, 0 = keiner
var focus_i := PackedInt32Array()   # und sein Platz in den Feldern, -1 = keiner, gilt nur waehrend des Takts
var opening := 0.0                  # Start direkt in der Angriffsphase: so lange kommt noch niemand (s)
var sweeping := false              # Beginn der Angriffsphase: Einheiten starten hinter dem Maze und raeumen es erst auf
var slow := PackedFloat32Array()    # Tempofaktor je Feld im Maze durch Frosttuerme
var slow_old := true                # muss neu berechnet werden
var tuerme := Tuerme.new()
var chains := PackedVector2Array()  # Paare Gegner, naechster Gegner; nur Optik
var hero_shots := PackedVector2Array()
var harm := PackedFloat64Array()    # Schaden je Spieler in dieser Runde: Held, Tuerme und Einheiten
var show_hits := false              # die Ansicht will jeden einzelnen Treffer sehen (Alt), zaehlt nicht zum Stand
var all_hits := PackedFloat32Array() # je Treffer x, y, Schaden, Spieler
var gains := PackedFloat32Array()   # je Abschuss x, y, Gold, XP; nur fuer die Zahlen in der Ansicht

var shots := PackedVector2Array()   # Paare Turm, Ziel; die Ansicht leert die Liste
var spawn_timer := 0.0
var spawning := true
var _queue := PackedInt32Array()    # Gegner der laufenden Gruppe, die noch herauskommen
var _queue_acc := 0.0
var _queue_rate := 0.0
var _frac := PackedFloat32Array()   # angesparte Bruchteile je Gegnerart
var _seen := {}
var entry_counter := 0
var deepest := 0                    # groesste Tiefe im Maze seit letztem Protokoll
var _heads := PackedInt32Array()    # Gegner je Feld als verkettete Liste
var _next := PackedInt32Array()
var per_cell := PackedInt32Array()  # Anzahl je Feld
var _range_cells := {}


func _init(config: Dictionary, seed_value := 0, players := 1) -> void:
	cfg = config
	if seed_value == 0: rng.randomize()
	else: rng.seed = seed_value
	type_keys = cfg.gegner.keys()
	for k: String in type_keys: types.append(cfg.gegner[k])
	boss_type = type_keys.find("boss")
	for t in types.size():
		special.append(1 if types[t].has("art") else 0)
		if t != boss_type and special[t] == 0: stream.append(t)
	eco.setup(cfg, players)
	harm.resize(players)
	focus.resize(players)
	focus_i.resize(players)
	speeds.resize(players)
	speeds.fill(1)
	_heads.resize(MazeGrid.N)
	slow.resize(MazeGrid.N)
	per_cell.resize(MazeGrid.N)
	units = Units.new(cfg)
	for p in players: heroes.add(self, p)
	selecting = cfg.spiel.get("heldenwahl", 0) > 0
	if cfg.start.andocktuerme > 0: _place_docks()
	_start_act()
	waiting = cfg.start.get("bereit", 0) > 0 and cfg.spiel.direkt <= 0


func submit(cmd: Dictionary) -> void:
	commands.append(cmd)


## Pause oder Rollenwahl: die Zeit steht, gebaut werden darf trotzdem.
func running() -> bool:
	return not paused and not ended() and not selecting and eco.ready()


## Ein Schritt im Mehrspieler: Befehle anwenden, und wenn die Zeit laeuft, ein Takt.
func step(cmds: Array) -> void:
	commands.append_array(cmds)
	if running(): tick()
	else: flush()


func flush() -> void:
	for c in commands: _apply(c)
	commands.clear()


## Das Spiel laeuft so schnell, wie es sich alle im Durchschnitt wuenschen.
func _average_speed() -> void:
	var sum := 0.0
	for p in speeds.size(): if not eco.list[p].away: sum += speeds[p]
	cfg.spiel.tempo = sum / eco.active()


func _leave(p: int) -> void:
	if eco.list[p].away or eco.active() == 1: return
	var gold_left := eco.list[p].gold
	gold_left += eco.sell_stock(self, p)
	eco.list[p].away = true
	halting.erase(p)
	paused = not halting.is_empty()
	eco.list[p].gold = 0.0
	eco.share(gold_left)
	queue.leave(p)
	heroes.leave(self, p)
	_average_speed()
	eco._take_random(self, p)
	shrink_at = time + 60.0
	focus[p] = 0
	check_start()
	check_production()
	event.emit("spieler_weg", {"spieler": p, "gold": gold_left})


func _come_back(p: int) -> void:
	if not eco.list[p].away: return
	eco.list[p].away = false
	heroes.back(self, p)
	_average_speed()
	_set_team(maxi(eco.team, eco.active()))
	if eco.active() >= eco.team: shrink_at = -1.0
	event.emit("spieler_zurueck", {"spieler": p})


func _set_team(n: int) -> void:
	eco.team = n
	cfg.spiel.spieler = n


## Maze-Phase: Gegner kommen, eigene Einheiten noch nicht.
func defending() -> bool:
	return stage == Stage.PLAY and not producing


## Angriffsphase: Tuerme schicken Einheiten, und im Baumenue gibt es Einheiten statt Tuermen.
func attacking() -> bool:
	return producing and (stage == Stage.PLAY or stage == Stage.WARN)


func player_factor() -> float:
	return cfg.gegner_strom.spieler_basis + cfg.gegner_strom.je_spieler * float(cfg.spiel.spieler)


## Eigene Einheiten wachsen mit dem Akt und der Spielerzahl wie die Gegner, sonst kaeme
## die Front in spaeteren Akten und grossen Teams nie voran. Allein in Akt 1 ist es 1.
func own_strength() -> float:
	return cfg.akte["einheiten_%d" % act] * player_factor() / (cfg.gegner_strom.spieler_basis + cfg.gegner_strom.je_spieler) * late()


## Um so viel sind die Gegner ueber die Staerke hinaus, die der Akt nach anstieg_s hat, weil das Team lange
## im Maze blieb. Das soll man im Maze spueren. Die eigenen Einheiten halten damit Schritt, sonst kaeme
## ein langsames Team an der Front in keinem spaeteren Akt mehr durch. In Akt 1 reicht es auch so.
func late() -> float:
	return act_factor() / maxf(0.01, cfg.akte["grundwert_%d" % act] * act_adapt) * (endless() if act > 1 else 1.0)


## Schaden eigener Einheiten. Er haengt schon am Turm, deshalb waechst er je Akt weniger.
func own_power() -> float:
	return own_strength() / cfg.akte["einheiten_%d" % act] * cfg.akte["einheiten_schaden_%d" % act] * hardness()


## Staerke neuer Gegner. Danach richtet sich ihr Schaden, ihr Leben waechst noch mehr, siehe life_power.
func strength() -> float:
	return cfg.gegner_strom.staerke * act_factor() * growth()


## Leben neuer Gegner, ohne Spielerzahl und Schwierigkeitsgrad
func life_power() -> float:
	return strength() * hardness()


## So viel mehr halten Gegner aus, als ihr Schaden waechst. In Akt 1 kommt es nach und nach, erst langsam,
## dann schneller. Eigene Einheiten treffen Gegner entsprechend haerter, sonst kippte die Front.
func hardness() -> float:
	var most: float = cfg.akte["haerte_%d" % act]
	if act > 1: return most
	var p := clampf((act_time - cfg.akte.haerte_ab_s) / maxf(1.0, cfg.akte.haerte_bis_s - cfg.akte.haerte_ab_s), 0.0, 1.0)
	return 1.0 + (most - 1.0) * p * p


## Schwierigkeitsgrad vom Anfang der Runde: Leben von Gegnern, Bossen und gegnerischen Gebaeuden
func grade() -> float:
	return cfg.schwierigkeit[cfg.spiel.schwierigkeit]


## Gegner werden in der Maze-Phase immer staerker, nach anstieg_s nur noch langsam (anstieg_danach je
## Minute). Wenn eigene Einheiten laufen, legt der Gegner langsam weiter zu (anstieg_front).
## Kein erreichtes Ziel macht sie auf einen Schlag haerter.
func growth() -> float:
	var t: float = act_time * (cfg.gegner_strom.folgeakt_tempo if act > 1 else 1.0)
	var front := lerpf(1.0, cfg.akte.anstieg_front, clampf(front_time / maxf(1.0, cfg.akte.anstieg_front_s), 0.0, 1.0))
	return lerpf(1.0, cfg.akte["anstieg_%d" % act], clampf(t / maxf(1.0, cfg.akte.anstieg_s), 0.0, 1.0)) * front * endless()


## Der langsame Anstieg ohne Obergrenze. Die Angriffsphase zaehlt nicht mit.
func endless() -> float:
	var full: float = cfg.akte.anstieg_s / (cfg.gegner_strom.folgeakt_tempo if act > 1 else 1.0)
	return 1.0 + cfg.akte.anstieg_danach * maxf(0.0, (act_time - front_time - full) / 60.0)


## So viel groesser ist diese Welle der Maze-Phase als die erste
func wave_size() -> float:
	if not defending(): return 1.0
	var g: Dictionary = cfg.gegner_strom
	return 1.0 + g.mehr_je_welle * minf(maze_waves, g.mehr_wellen) + g.mehr_danach * maxf(0.0, maze_waves - g.mehr_wellen)


## Grundwert des Akts, leicht an das Team angepasst. Nie schwaecher, als der letzte Akt aufhoerte.
func act_factor() -> float:
	return maxf(cfg.akte["grundwert_%d" % act] * act_adapt, act_floor)


## Schaden neuer Gegner. Er waechst je Akt langsamer als ihr Leben, sonst waeren Helden sofort tot.
func enemy_power() -> float:
	return strength() * cfg.akte["schaden_%d" % act]


func reward() -> float:
	return cfg.akte["belohnung_%d" % act] * (1.0 + cfg.akte.anstieg_belohnung * (growth() - 1.0))


## Spielzeit seit dem Losgehen
func clock() -> float:
	return 0.0 if waiting else time - began


## Anfang der Runde: Sind alle bereit, geht es gleich los.
func check_start() -> void:
	if not waiting or not eco.all_voted(): return
	waiting = false
	began = time
	eco.new_act()
	# Der Zeitplan des Akts bleibt gleich, nur die Ruhe vor der ersten Gruppe faellt weg.
	act_time = maxf(0.0, cfg.gegner_strom.vorlauf_s - cfg.start.vorlauf_s)
	spawn_timer = cfg.start.vorlauf_s
	minis.first_in = spawn_timer
	event.emit("los", {})


## Phasenwechsel: Haben alle das Einheiten-Upgrade, spawnen die Tuerme bis zum Ende des Akts.
func check_production() -> void:
	if not producing and not waiting and stage == Stage.PLAY and eco.all_voted(): set_production(true)


func set_production(on: bool) -> void:
	if on and not producing and not waiting: _clear_maze()
	producing = on
	sweeping = on and foes_behind() > 0
	wave_kinds.clear()
	wave_players.clear()
	if not on: return
	units.line = MazeGrid.FRONT_START      # sonst gehoerte Stoersender 2 noch von der letzten Front her uns
	if anchored:
		anchored = false
		heroes.launch(self)
	# Beide Seiten laufen zugleich los: Mit dem ersten eigenen Schub steht der erste Trupp des Gegners bereit,
	# siehe Marsch.muster. Seine naechste Gruppe kommt danach.
	march.first = true
	spawn_timer = maxf(spawn_timer, cfg.gegner_strom.gruppe_alle_s)
	# Der erste Schub kommt gleich nach der Explosion, aus jedem Turm eine Einheit. Wer nur mit jedem dritten Schub
	# dran ist (Mauern), wechselt sich ab.
	wave_timer = cfg.front.get("erster_schub_s", 0.0) if opening <= 0.0 else 0.0
	for a in eco.list: a.stock_wait.clear()
	var turn := 0
	for c in producers:
		var steps := maxi(1, roundi(cfg.bauteile[parts[c].kind].einheit_alle_s / maxf(0.5, cfg.front.schub_alle_s)))
		parts[c].spawn = (turn % steps) * float(cfg.front.schub_alle_s)
		if steps > 1: turn += 1
	event.emit("einheiten_frei", {"level": heroes.list[0].level, "bauwert": part_value})


## Beginn der Angriffsphase: In dem Moment, in dem die Helden abspringen, vernichtet eine Explosion alle Gegner vor
## und in dem Maze. Gold und XP gibt es dafuer wie sonst, aber hoechstens einen Kern, siehe MiniBosse.died.
func _clear_maze() -> void:
	_queue.clear()
	if cfg.front.get("explosion", 0) <= 0: return
	var dead := PackedVector2Array()
	for i in count:
		if e_guard[i] > 0 or e_type[i] == boss_type or e_cx[i] > MazeGrid.FRONT_START + cfg.gegner_strom.vor_maze_m + 14.0: continue
		dead.append(Vector2(e_cx[i], e_cy[i]))
		e_hp[i] = 0.0
	clearing = true
	clear_kern = false
	fight.shocks.append({"at": Vector2(MazeGrid.WP) + Vector2(0.5, 0.5), "r": 48.0, "dead": dead, "maze": true})
	event.emit("maze_explosion", {"anzahl": dead.size()})


## Runde ohne die erste Maze-Phase: Alle haben, was diese Phase sonst einbringt, und die Gegner sind so weit wie
## dann. Bevor sie und die ersten eigenen Einheiten loslaufen, bleibt kurz Zeit zum Kaufen und Freischalten.
func _open_direct() -> void:
	var d: Dictionary = cfg.direkt
	act_time = d.phase_1_s
	for t in stream: _seen[t] = true
	base.finish(self)
	eco.share(maxf(0.0, d.gold - cfg.spiel.startgold))
	eco.give_kerne(int(d.kerne))
	for h in heroes.list:
		h.level = maxi(h.level, int(d.level))
		h.hp = Heroes.max_hp(self, h)
	set_production(true)
	opening = d.vorlauf_s


## Gegner in der eigenen Base und im Maze, also auf der eigenen Seite der DMZ
func foes_behind() -> int:
	var n := 0
	for i in count: if e_x[i] < MazeGrid.DMZ_X and e_hp[i] > 0.0: n += 1
	return n


## Gummiband: Wer mit dem Ruecken zur Wand steht, spawnt schneller.
func own_rate() -> float:
	return 1.0 + cfg.front.gummiband * maxf(0.0, 1.0 - 2.0 * units.progress())


## Solange eigene Einheiten kommen, schickt der Gegner mehr Gruppen (gegendruck). Sein Nachschub laesst mit der
## Dauer der Angriffsphase nach (gegendruck_ende), so gewinnt man nach und nach die Oberhand.
func enemy_rate() -> float:
	return (1.0 + cfg.front.gummiband_gegner * maxf(0.0, 2.0 * units.progress() - 1.0)) * ((cfg.front.gegendruck + cfg.front.gegendruck_je_mitspieler * (cfg.spiel.spieler - 1.0)) * lerpf(1.0, cfg.front.gegendruck_ende, clampf(front_time / maxf(1.0, cfg.front.gegendruck_s), 0.0, 1.0)) if producing else 1.0)


func _spawn_own() -> void:
	# Solange der Boss lebt, gibt es keinen Nachschub, auch nicht nach einer Rueckeroberung.
	if not attacking() or opening > 0.0: return
	if sweeping and foes_behind() == 0:
		sweeping = false
		event.emit("maze_frei", {})
	var rate := PackedFloat32Array()
	for p in eco.list.size(): rate.append(DT * own_rate() * (1.0 + eco.effect(self, p, "einheit_nachschub")))
	for c in producers:
		var p: Dictionary = parts[c]
		p.spawn -= rate[p.player]
		if p.spawn > 0.0: continue
		var k: Dictionary = cfg.bauteile[p.kind]
		p.spawn += maxf(0.5, k.einheit_alle_s)
		for n in int(k.get("einheit_zahl", 1)):
			wave_kinds.append(units.sources.find(p.kind))
			wave_players.append(p.player)
	# Gekaufte Einheiten kommen, als staende ihr Turm schon.
	for p in eco.list.size():
		var a := eco.list[p]
		for kind: String in a.stock:
			if a.stock[kind] <= 0: continue
			a.stock_wait[kind] = a.stock_wait.get(kind, 0.0) - rate[p]
			if a.stock_wait[kind] > 0.0: continue
			var k: Dictionary = cfg.bauteile[kind]
			a.stock_wait[kind] += maxf(0.5, k.einheit_alle_s)
			for n in int(k.get("einheit_zahl", 1)) * int(a.stock[kind]):
				wave_kinds.append(units.sources.find(kind))
				wave_players.append(p)
	# Die Tuerme bestimmen nur, wie viele kommen. Alle laufen gemeinsam als Schub los.
	wave_timer -= DT
	if wave_timer > 0.0: return
	wave_timer += maxf(0.5, cfg.front.schub_alle_s)
	if march.first: march.muster(self, own_wave())
	units.spawn_rows(self, wave_kinds, wave_players)
	wave_kinds.clear()
	wave_players.clear()


## Staerke des Schubs, der gleich losgeht: [Leben, Schaden je Sekunde, Anzahl]
func own_wave() -> Array[float]:
	var worth := {}
	var out: Array[float] = [0.0, 0.0, float(wave_kinds.size())]
	for i in wave_kinds.size():
		var key := Vector2i(wave_kinds[i], wave_players[i])
		if not worth.has(key):
			var from: String = "" if key.x < units.types.size() else units.sources[key.x]
			var kind: String = units.type_keys[key.x] if from == "" else cfg.bauteile[from].einheit
			var v := units.values(self, kind, key.y, from)
			# Sprenglaeufer treffen nur einmal, ihr Schaden zaehlt wie ueber drei Sekunden.
			worth[key] = Vector2(v.hp, v.dps * (1.0 + eco.effect(self, key.y, "einheit_schaden")) / (3.0 if cfg.einheiten[kind].art == "spreng" else 1.0))
		out[0] += worth[key].x
		out[1] += worth[key].y
	return out


func tick() -> void:
	if ended(): return
	flush()
	if ended(): return
	if ticks == 0 and cfg.spiel.direkt > 0: _open_direct()
	time += DT
	ticks += 1
	opening = maxf(0.0, opening - DT)
	if opening > 0.0 or waiting: pass
	elif stage == Stage.PLAY or stage == Stage.WARN: act_time += DT
	if producing and opening <= 0.0: front_time += DT
	if shrink_at >= 0.0 and time >= shrink_at:
		shrink_at = -1.0
		_set_team(eco.active())
		event.emit("team_kleiner", {"anzahl": eco.team})
	if spawning and stage == Stage.PLAY and opening <= 0.0 and not waiting:
		spawn_timer -= DT * enemy_rate()
		if spawn_timer <= 0.0:
			spawn_timer += maxf(0.5, cfg.gegner_strom.gruppe_alle_s)
			spawn_group()
			minis.next_wave(self)
		_release_group()
	var min_entry := _move()
	_find_focus()
	tuerme.tick(self)
	eco.tick(self)
	heroes.tick(self)
	_spawn_own()
	march.tick(self)
	units.tick(self)
	base.tick(self)
	queue.tick(self)
	minis.tick(self)
	fight.armor(self)
	var boss_dead := _remove_dead()
	clearing = false
	_release_sold(min_entry)
	_update_stage(boss_dead)


# --- Befehle -----------------------------------------------------------------

func _apply(c: Dictionary) -> void:
	if selecting and not c.type in ["held_wahl", "held_fest", "verlassen", "zurueck", "pause", "wert"]: return
	match c.type:
		"held_wahl": if selecting: heroes.choose(self, c.get("player", 0), c.held)
		"held_fest": if selecting: heroes.confirm(self, c.get("player", 0), c.an)
		"bauen":
			var why := check_build(c.cell, c.kind, c.get("player", 0))
			if why == "" and parts.has(c.cell): _replace(c.cell, c.kind, c.get("player", 0), c.get("dir", -1))
			elif why == "": _build(c.cell, c.kind, c.get("player", 0), c.get("dir", -1))
			else:
				# Mit "warten" wird vorgemerkt, was nur jetzt gerade nicht geht.
				if c.get("warten", false): why = queue.add(self, c.cell, c.kind, c.get("player", 0), c.get("dir", -1))
				if why != "": event.emit("bau_verweigert", {"spieler": c.get("player", 0), "grund": why, "feld": c.cell})
		"vormerken":
			var why := queue.add(self, c.cell, c.kind, c.get("player", 0), c.get("dir", -1))
			if why != "": event.emit("bau_verweigert", {"spieler": c.get("player", 0), "grund": why, "feld": c.cell})
		"vormerkung_weg": queue.cancel(self, c.cell, c.get("player", 0))
		"ziel":
			# Am Heldenturm stellt jeder nur seinen eigenen Helden ein.
			if is_dock(c.cell):
				if parts[c.cell].player == c.get("player", 0) and Tuerme.ZIELE_HELD.has(c.ziel): parts[c.cell].ziel = c.ziel
			elif parts.has(c.cell) and parts[c.cell].ziel != "" and Tuerme.ZIELE.has(c.ziel): parts[c.cell].ziel = c.ziel
		"fokus":
			# Alle eigenen Tuerme zielen auf diesen Gegner, sobald er in ihrer Reichweite ist. 0 hebt es auf.
			focus[c.get("player", 0)] = c.gegner if e_id.has(c.gegner) else 0
		"tempo":
			speeds[c.get("player", 0)] = clampi(c.stufe, 1, 4)
			_average_speed()
		"kerne":
			eco.list[c.get("player", 0)].kerne += int(c.menge)
			event.emit("option_kerne", {"menge": c.menge})
		"linie_hoch": _raise_line(c.kind, c.get("player", 0))
		"abreissen": _sell(c.cell, c.get("player", 0))
		"gegner":
			for i in int(c.anzahl): _spawn(stream[i % stream.size()], Vector2i(-1, -1))
			event.emit("option_gegner", {"anzahl": c.anzahl})
		"minibosse":
			_spawn(type_keys.find(c.art), Vector2i(-1, -1))
			event.emit("option_minibosse", {"art": c.art})
		"gold":
			eco.list[c.get("player", 0)].gold += c.menge
			event.emit("option_gold", {"menge": c.menge})
		"arbeiter", "upgrade", "einheiten_upgrade", "kredit", "tilgen", "rolle", "karte", "gold_geben", "kaufen", "abbestellen":
			var why := eco.command(self, c)
			if why != "": event.emit("bau_verweigert", {"spieler": c.get("player", 0), "grund": why})
		"pause":
			var who: int = c.get("player", 0)
			if not c.an: halting.erase(who)
			elif not who in halting and not eco.list[who].away: halting.append(who)
			paused = not halting.is_empty()
			event.emit("pause", {"an": paused, "spieler": c.get("player", 0)})
		"wert":
			GameConfig.set_value(cfg, c.pfad, c.wert)
			slow_old = true
		"gold_bitte": if cfg.schalter.gold_anfragen > 0: event.emit("gold_bitte", {"spieler": c.get("player", 0)})
		"markieren": event.emit("markiert", {"spieler": c.get("player", 0), "pos": c.pos, "gegner": c.get("gegner", 0), "text": c.get("text", "")})
		"mini_rufen":
			var why := minis.call_one(self, c.get("player", 0))
			if why != "": event.emit("bau_verweigert", {"spieler": c.get("player", 0), "grund": why})
		"verlassen": _leave(c.player)
		"zurueck": _come_back(c.player)
		"stoersender": base.set_jammers(self, c.an)
		"produktion": set_production(c.an)
		"aufbau":
			act_time = maxf(act_time, cfg.gegner_strom.vorlauf_s + minf(1e5, maxf(cfg.akte.anstieg_s, cfg.akte.haerte_bis_s)))
			spawn_timer = minf(spawn_timer, 0.0)
			base.finish(self)
			event.emit("option_aufbau", {})
		"base_weg":
			if stage == Stage.PLAY:
				base.set_jammers(self, false)
				base.clear(self)
				event.emit("option_base_weg", {})
		"akt":
			if stage != Stage.CARDS: _end_act()
		"einheiten":
			var kinds := PackedInt32Array()
			var players := PackedInt32Array()
			# Sonst nur die erste Art, mit alle von jedem Bauteil etwas
			var all: int = units.sources.size() - units.types.size() if c.get("alle", false) else 0
			for i in int(c.anzahl): kinds.append(units.types.size() + i % all if all > 0 else 0)
			players.resize(kinds.size())
			units.spawn_rows(self, kinds, players)
			event.emit("option_einheiten", {"anzahl": c.anzahl})
		_: heroes.command(self, c)


## "" = erlaubt, sonst der Grund als Text.
func check_build(c: Vector2i, kind: String, player := 0) -> String:
	if not cfg.bauteile.has(kind): return "Dieses Bauteil gibt es nicht"
	var money := eco.list[player].gold
	var trap := Tuerme.is_trap(cfg.bauteile[kind])
	if not MazeGrid.MAZE.has_point(c): return "Nur im Maze-Feld kann gebaut werden"
	if kind == "andockturm": return DOCK_RULE
	if not eco.unlocked(self, player, kind): return "%s zuerst freischalten" % cfg.bauteile[kind].name
	if parts.has(c):
		# Ersetzen: das Feld bleibt gesperrt, am Weg aendert sich nichts.
		if parts[c].leaving >= 0: return "Dieser Turm verschwindet erst, wenn die Gegner im Maze weg sind"
		var why := swap_block(c, kind)
		return why if why != "" else "Nicht genug Gold" if money < swap_cost(c, kind, player) else ""
	if c == MazeGrid.WP: return "Der Wegpunkt muss frei bleiben"
	if money < eco.due(self, player, kind): return "Nicht genug Gold"
	return "" if trap else check_site(c, grid)


## Warum sich das Teil auf diesem Feld nicht durch das andere ersetzen laesst, "" = geht
func swap_block(c: Vector2i, kind: String) -> String:
	var trap := Tuerme.is_trap(cfg.bauteile[kind])
	if parts[c].kind == kind: return "Hier steht schon %s" % cfg.bauteile[kind].name
	if is_dock(c) or kind == "andockturm": return DOCK_RULE
	if trap and not Tuerme.is_trap(cfg.bauteile[parts[c].kind]): return "Fallen gehören auf den Weg der Gegner"
	if not trap and Tuerme.is_trap(cfg.bauteile[parts[c].kind]): return "Hier liegt eine Falle, erst abreißen"
	return ""


## Eigene Tuerme derselben Linie, die noch eine kleinere Stufe haben und nicht schon dafuer vorgemerkt sind
func older(kind: String, player: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var k: Dictionary = cfg.bauteile.get(kind, {})
	if not k.has("linie") or k.has("aus"): return out
	for c: Vector2i in parts:
		var p: Dictionary = parts[c]
		var o: Dictionary = cfg.bauteile[p.kind]
		if p.player != player or p.leaving >= 0 or o.get("linie", "") != k.linie or o.has("aus") or o.stufe >= k.stufe: continue
		if queue.marks.has(c) and queue.marks[c].kind == kind: continue
		out.append(c)
	return out


## Hebt alle diese Tuerme auf einmal an. Wofuer das Gold nicht reicht, das wird vorgemerkt.
func _raise_line(kind: String, player: int) -> void:
	if not eco.unlocked(self, player, kind) or attacking(): return
	for c in older(kind, player):
		if check_build(c, kind, player) == "": _replace(c, kind, player)
		else: queue.add(self, c, kind, player, -1)


## Wo gerade Gegner im Weg sind: [Feld im Zonen-Raster -> 1 = steht oder tritt gleich jemand
## darauf, alle Felder, von denen aus Gegner weiterlaufen muessen]
func crowded() -> Array:
	var on := PackedByteArray()
	on.resize(MazeGrid.N)
	var need := PackedInt32Array()
	for i in count:
		var x := e_x[i]
		if x > MazeGrid.ZONE_X: continue
		var y := e_y[i]
		on[MazeGrid.idx(x, y)] = 1
		x += MazeGrid.DX[e_dir[i]]
		y += MazeGrid.DY[e_dir[i]]
		on[MazeGrid.idx(x, y)] = 1
		if x < MazeGrid.ZONE_X: need.append(MazeGrid.idx(x, y))
	return [on, need]


## Darf auf diesem freien Feld gebaut werden? g ist das Feld mit allem, was schon steht oder
## in einer Linie davor geplant ist.
func check_site(c: Vector2i, g: MazeGrid) -> String:
	if c == MazeGrid.WP: return "Der Wegpunkt muss frei bleiben"
	var need := PackedInt32Array()
	for i in count:
		var x := e_x[i]
		if x > MazeGrid.ZONE_X: continue
		var y := e_y[i]
		var nx := x + MazeGrid.DX[e_dir[i]]
		var ny := y + MazeGrid.DY[e_dir[i]]
		if (x == c.x and y == c.y) or (nx == c.x and ny == c.y): return "Hier steht gerade ein Gegner"
		if nx < MazeGrid.ZONE_X: need.append(MazeGrid.idx(nx, ny))
	if not g.connected_with([c], need): return "Das würde den Weg komplett versperren"
	return ""


## Fester Platz des Heldenturms: zwei senkrechte Dreierreihen links und rechts vom Wegpunkt, je
## Spieler einer. Zuerst die Mitte, dann oben, dann unten. Niemand baut ihn oder reisst ihn ab.
static func dock_cell(p: int) -> Vector2i:
	return MazeGrid.WP + Vector2i(-2 if p % 2 == 0 else 2, [0, -2, 2][p / 2 % 3])


## Alle Helden beginnen angedockt.
func _place_docks() -> void:
	anchored = cfg.start.bindung > 0
	for p in heroes.list.size():
		var c := dock_cell(p)
		parts[c] = _new_part("andockturm", 0.0, p)
		parts[c].ziel = "nah"
		grid.set_blocked(c, true)
		heroes.place_in(heroes.list[p], c)
	grid.recompute()
	parts_version += 1


func is_dock(c: Vector2i) -> bool:
	return parts.has(c) and parts[c].kind == "andockturm"


func _new_part(kind: String, paid: float, player: int) -> Dictionary:
	var k: Dictionary = cfg.bauteile[kind]
	return {"kind": kind, "paid": paid, "cool": 0.0, "leaving": -1, "player": player, "spawn": float(k.get("einheit_alle_s", 0.0)), "ziel": k.get("ziel", ""), "dir": 0, "hold": 0.0}


## Strahl ausrichten: wie gewuenscht oder so, dass er moeglichst viel vom Laufweg trifft
func _aim_part(c: Vector2i, dir: int) -> void:
	var p: Dictionary = parts[c]
	if cfg.bauteile[p.kind].get("art", "") != "strahl": return
	p.dir = dir if dir >= 0 and dir < 4 else tuerme.best_dir(self, c, int(tower_range(p.player, p.kind)), grid.route())


func _build(c: Vector2i, kind: String, player: int, dir := -1) -> void:
	var paid := eco.price(self, player, kind)
	eco.list[player].gold -= eco.due(self, player, kind)
	eco.take_stock(self, player, kind)
	queue.drop(c)
	parts[c] = _new_part(kind, paid, player)
	_list_part(c, kind)
	part_value += paid
	if not Tuerme.is_trap(cfg.bauteile[kind]):
		grid.set_blocked(c, true)
		grid.recompute()
	_aim_part(c, dir)
	parts_version += 1
	event.emit("gebaut", {"spieler": player, "teil": kind, "feld": c, "laufweg": grid.route_length()})


func _list_part(c: Vector2i, kind: String) -> void:
	var k: Dictionary = cfg.bauteile[kind]
	if k.has("schuss_alle_s"): shooters.append(c)
	if k.has("einheit"): producers.append(c)
	slow_old = true


func _unlist_part(c: Vector2i) -> void:
	shooters.erase(c)
	producers.erase(c)
	slow_old = true


## Frosttuerme wirken auf alle Felder in Reichweite. Mehrere zaehlen nicht zusammen, der staerkste gilt.
func _spread_slow() -> void:
	slow_old = false
	slow.fill(1.0)
	for c: Vector2i in parts:
		var p: Dictionary = parts[c]
		if p.leaving >= 0 or minis.dark.has(c) or not cfg.bauteile[p.kind].has("bremsen"): continue
		var f := maxf(0.1, 1.0 - cfg.bauteile[p.kind].bremsen)
		for ci in _cells_in_range(c, tower_range(p.player, p.kind)): slow[ci] = minf(slow[ci], f)


## Schaden je Schuss samt Karten
func tower_damage(player: int, kind: String, what := "schaden") -> float:
	return cfg.bauteile[kind].get(what, 0.0) * (1.0 + eco.effect(self, player, "turm_schaden"))


## Preis fuers Ersetzen. Der bezahlte Preis wird voll angerechnet. Ist das neue Teil
## billiger, gibt es den Unterschied wie beim Abreissen anteilig zurueck (negativ).
## Fremde Teile kosten den vollen Preis, ihr Besitzer bekommt sein Gold zurueck. Was schon als Einheit
## gekauft wurde, kostet nichts mehr.
func swap_cost(c: Vector2i, kind: String, player := 0) -> float:
	var due := eco.due(self, player, kind)
	if is_foreign(c, player): return due
	var diff: float = due - parts[c].paid
	return diff if diff >= 0.0 else diff * cfg.spiel.abriss_erstattung


## Bauteile gehoeren dem, der sie gebaut hat. Aendern darf sie jeder. Ist der Besitzer weg,
## gehoeren sie dem Team.
func is_foreign(c: Vector2i, player: int) -> bool:
	return parts[c].player != player and not eco.list[parts[c].player].away


func _replace(c: Vector2i, kind: String, player: int, dir := -1) -> void:
	var old: Dictionary = parts[c]
	var cost := swap_cost(c, kind, player)
	var paid := eco.price(self, player, kind)
	var refund := 0.0
	if is_foreign(c, player):
		refund = old.paid * cfg.spiel.abriss_erstattung
		eco.list[old.player].gold += refund
	eco.list[player].gold -= cost
	eco.take_stock(self, player, kind)
	part_value += paid - old.paid
	queue.drop(c)
	parts[c] = _new_part(kind, paid, player)
	# Beim Aufwerten bleibt die eingestellte Zielwahl.
	var line: String = cfg.bauteile[kind].get("linie", "")
	if line != "" and line == cfg.bauteile[old.kind].get("linie", "") and parts[c].ziel != "": parts[c].ziel = old.ziel
	_unlist_part(c)
	_list_part(c, kind)
	_aim_part(c, dir)
	parts_version += 1
	event.emit("ersetzt", {"spieler": player, "vorher": old.kind, "teil": kind, "feld": c, "kosten": cost, "besitzer": old.player, "gold": refund})


func _sell(c: Vector2i, player: int) -> void:
	if not parts.has(c) or parts[c].leaving >= 0: return
	if is_dock(c):
		event.emit("bau_verweigert", {"spieler": player, "grund": DOCK_RULE, "feld": c})
		return
	var p: Dictionary = parts[c]
	var back: float = p.paid * cfg.spiel.abriss_erstattung
	if p.player == player or is_foreign(c, player): eco.list[p.player].gold += back
	else: eco.share(back)
	part_value -= p.paid
	queue.drop(c)
	_unlist_part(c)
	if Tuerme.is_trap(cfg.bauteile[p.kind]): parts.erase(c)
	else: p.leaving = entry_counter
	parts_version += 1
	event.emit("abgerissen", {"spieler": player, "teil": p.kind, "feld": c, "besitzer": p.player, "gold": back})


func entry_in_maze() -> bool:
	for i in count:
		if e_entry[i] > 0: return true
	return false


## Verkaufte Tuerme sperren weiter, bis alle weg sind, die beim Verkauf im Maze waren.
func _release_sold(min_entry: int) -> void:
	var changed := false
	for c: Vector2i in parts.keys():
		var l: int = parts[c].leaving
		if l >= 0 and min_entry > l:
			parts.erase(c)
			grid.set_blocked(c, false)
			changed = true
	if changed:
		grid.recompute()
		parts_version += 1


# --- Gegner ------------------------------------------------------------------

func spawn_group() -> void:
	_queue_out()
	var fill := filling()
	for t in stream:
		var share := ramp(t) * base.stream_share(self) * fill
		if share <= 0.0: continue
		if not _seen.has(t):
			_seen[t] = true
			_frac[t] = 0.99
			if act_time > cfg.gegner_strom.vorlauf_s + 1.0: event.emit("neue_gegner", {"typ": type_keys[t]})
		_frac[t] += types[t].anzahl * cfg.gegner_strom.gruppen_faktor * share * wave_size()
		for i in int(_frac[t]): _queue.append(t)
		_frac[t] -= int(_frac[t])
	# Die Gruppe kommt dicht hintereinander heraus und trifft deshalb als Welle ein.
	_queue_rate = _queue.size() / clampf(cfg.gegner_strom.gruppe_dauer_s, DT, maxf(DT, cfg.gegner_strom.gruppe_alle_s))
	_queue_acc = 1.0
	if defending(): maze_waves += 1


## Solange in Akt 1 noch Arten fehlen, kommen von den anderen mehr, damit eine Gruppe zusammen etwa so viel
## aushaelt wie mit allen. Wie viel davon ausgeglichen wird, sagt auffuellen (0 bis 1).
func filling() -> float:
	var g: Dictionary = cfg.gegner_strom
	if act > 1 or g.get("auffuellen", 0.0) <= 0.0: return 1.0
	var all := 0.0
	var here := 0.0
	for t in stream:
		all += types[t].anzahl * types[t].leben
		here += types[t].anzahl * types[t].leben * ramp(t)
	if here <= 0.0: return 1.0
	var want := lerpf(g.auffuellen_start, 1.0, clampf((act_time - g.vorlauf_s) / maxf(1.0, g.auffuellen_s), 0.0, 1.0))
	return maxf(1.0, lerpf(1.0, want * all / here, g.auffuellen))


## Gegner in einer vollen Gruppe, wenn sie jetzt kaeme
func group_size() -> float:
	var sum := 0.0
	for t in stream: sum += types[t].anzahl * ramp(t)
	return sum * filling() * cfg.gegner_strom.gruppen_faktor * base.stream_share(self) * wave_size()


## Leben einer Gruppe, wie sie gerade neu ins Maze kommt. Daran misst die Ansicht, wie voll es dort ist.
func group_life() -> float:
	var sum := 0.0
	for t in stream: sum += types[t].anzahl * types[t].leben * ramp(t)
	return sum * filling() * cfg.gegner_strom.gruppen_faktor * wave_size() * life_power() * player_factor() * grade()


## Leben aller Gegner im Maze und kurz davor, ohne Mini-Bosse
func maze_life() -> float:
	var sum := 0.0
	for i in count: if e_cx[i] < MazeGrid.FRONT_START + 20.0 and special[e_type[i]] == 0 and e_type[i] != boss_type: sum += maxf(0.0, e_hp[i])
	return sum


## Anteil der vollen Anzahl dieser Art: 0 bis zu ihrer Startzeit, danach langsam steigend.
## Eine Art kann mit einem eigenen Anteil anfangen (rampe_start beim Gegner).
func ramp(t: int) -> float:
	if act > 1 and cfg.akte.folgeakt_voll > 0: return 1.0     # spaetere Akte beginnen mit vollen Wellen
	var since := type_in(t)
	if since > 0.0: return 0.0
	return lerpf(types[t].get("rampe_start", cfg.gegner_strom.rampe_start), 1.0, clampf(-since / maxf(1.0, cfg.gegner_strom.rampe_s), 0.0, 1.0))


## Sekunden im Zeitplan des Akts, bis diese Art kommt. Negativ = so lange schon da.
func type_in(t: int) -> float:
	return types[t].ab_s - (act_time - cfg.gegner_strom.vorlauf_s) * (cfg.gegner_strom.folgeakt_tempo if act > 1 else 1.0)


func _release_group() -> void:
	if _queue.is_empty(): return
	_queue_acc += _queue_rate * DT * enemy_rate()
	while _queue_acc >= 1.0 and not _queue.is_empty():
		_queue_acc -= 1.0
		var k := rng.randi() % _queue.size()
		_spawn(_queue[k], Vector2i(-1, -1))
		_queue.remove_at(k)


func _queue_out() -> void:
	for t in _queue: _spawn(t, Vector2i(-1, -1))
	_queue.clear()


## n Gegner im Verhaeltnis der normalen Gruppe, aus allen Arten, die es schon gibt
func _mix(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var total := 0.0
	var here := stream.filter(func(t: int) -> bool: return ramp(t) > 0.0 or act_time <= 0.0)
	if here.is_empty(): here = Array(stream)      # ganz am Anfang, noch vor der ersten Gruppe
	for t: int in here: total += types[t].anzahl
	var acc := 0.0
	for t: int in here:
		acc += n * types[t].anzahl / maxf(1.0, total)
		while out.size() < roundi(acc): out.append(t)
	return out


## Ein zerstoerter Spawner setzt viele Gegner auf einmal frei.
func burst(b: EnemyBase.Building, n: int) -> void:
	var side := base.list.find(b) - EnemyBase.OUTER[0]
	if side >= 0 and side < EnemyBase.OUTER.size():
		for t in _mix(n): _spawn(t, Vector2i(base.wege.wachplatz(side, next_id)))
		return
	for t in _mix(n):
		var x := b.rect.position.x + rng.randi_range(-2, 5)
		var half := MazeGrid.half_width(x)
		_spawn(t, Vector2i(x, clampi(b.rect.position.y + rng.randi_range(-2, 5), MazeGrid.MID - half, MazeGrid.MID + half - 1)))


## Wo neue Gegner erscheinen: in der Maze-Phase gleich vor dem Maze, sonst vor einem Spawner ihrer Base
func entry_cell(main := false) -> Vector2i:
	var d: float = cfg.gegner_strom.vor_maze_m
	if d <= 0.0 or not defending(): return base.exit_cell(rng, main)
	return Vector2i(MazeGrid.FRONT_START + int(d) + rng.randi_range(0, 4), MazeGrid.MID + rng.randi_range(-13, 12))


func _spawn(t: int, at: Vector2i, phase := TO_WP) -> void:
	var ty: Dictionary = types[t]
	base.from_strong = false
	if at.x < 0: at = entry_cell(special[t] == 1 or t == boss_type)
	var elite := base.from_strong and special[t] == 0
	var pow_: float = life_power() * player_factor() * (cfg.base.stark_einheit_leben if elite else 1.0)
	var hp: float = ty.leben * pow_
	# Der Boss hat je Akt ein eigenes Leben. Mit der Spielerzahl waechst es wie bei allen Gegnern:
	# Auch allein stehen am Ende eines Akts viele starke Tuerme.
	if t == boss_type: hp = ty.leben * player_factor() / (cfg.gegner_strom.spieler_basis + cfg.gegner_strom.je_spieler * 6.0) * cfg.akte["boss_%d" % act] * act_adapt
	if special[t] == 1: hp *= cfg.minibosse.leben
	hp *= grade()
	var extra := march.now(self) if special[t] == 0 and t != boss_type else 1.0
	hp *= extra
	var ox := rng.randf_range(-0.28, 0.28)
	var oy := rng.randf_range(-0.28, 0.28)
	e_id.append(next_id); next_id += 1
	e_type.append(t); e_hp.append(hp); e_max.append(hp)
	e_speed.append(ty.tempo * rng.randf_range(0.95, 1.05))
	e_phase.append(phase); e_x.append(at.x); e_y.append(at.y)
	e_dir.append(4); e_t.append(1.0)
	e_from.append(4)
	e_vx.append(0.0); e_vy.append(0.0)
	e_wx.append(e_speed[-1] * -cfg.gegner_strom.tempo); e_wy.append(0.0)
	e_flank.append(0.0); e_still.append(0)
	e_ox.append(ox); e_oy.append(oy)
	e_px.append(at.x + 0.5 + ox); e_py.append(at.y + 0.5 + oy)
	e_cx.append(at.x + 0.5 + ox); e_cy.append(at.y + 0.5 + oy)
	if at.x < MazeGrid.ZONE_X:
		entry_counter += 1
		e_entry.append(entry_counter)
	else: e_entry.append(0)
	e_aggro.append(0); e_guard.append(0)
	e_pow.append(extra * enemy_power() * player_factor() * (cfg.base.stark_einheit_schaden if elite else 1.0))
	e_elite.append(1 if elite else 0)
	e_foe.append(-1)
	e_best.append(0.0); e_chase.append(0.0); e_rest.append(0.0)
	e_stop.append(0.0); e_ice.append(0.0); e_air.append(0.0); e_burn.append(0.0); e_burn_by.append(-1); e_burn_end.append(0.0); e_chill.append(0.0); e_chill_end.append(0.0); e_weak.append(0.0); e_weak_end.append(0.0)
	e_stuns.append(0); e_frosts.append(0); e_shoves.append(0); e_jump.append(-99.0); e_troop.append(0); e_depth.append(0.0); e_lane.append(0.0); e_off.append(0); e_under.append(0)
	e_kx.append(0.0); e_ky.append(0.0); e_gx.append(0.0); e_gy.append(0.0)
	_next.append(-1)
	count += 1
	if special[t] == 1: minis.born(self, count - 1)


## Jeder Treffer laeuft hierdurch. Liefert, was wirklich ankam. who = Spieler, dem der Schaden zaehlt
func wound(i: int, dmg: float, who := -1) -> float:
	if e_weak_end[i] > time: dmg *= 1.0 + e_weak[i]
	if special[e_type[i]] == 1: dmg = minis.soak(self, i, dmg)
	if who >= 0: harm[who] += clampf(e_hp[i], 0.0, dmg)
	if show_hits: note_hit(e_cx[i], e_cy[i], dmg, who)
	e_hp[i] -= dmg
	return dmg


## Nur fuer die Zahlen der Ansicht, solange dort Alt gehalten wird
func note_hit(x: float, y: float, dmg: float, who: int) -> void:
	if who >= 0 and all_hits.size() < 12000: all_hits.append_array([x, y, dmg, who])


## Bewegt alle Gegner und liefert die kleinste Eintrittsnummer, die noch im Maze ist.
func _move() -> int:
	const ZX := MazeGrid.ZONE_X
	const GW := MazeGrid.W
	const GY := MazeGrid.Y0
	var min_entry := 1 << 60
	var pace: float = DT * cfg.gegner_strom.tempo
	_heads.fill(-1)
	per_cell.fill(0)
	if slow_old: _spread_slow()
	for i in count:
		e_px[i] = e_cx[i]
		e_py[i] = e_cy[i]
		var x := e_x[i]
		if x >= ZX:
			_walk_free(i)
			if e_x[i] >= ZX:
				e_entry[i] = 0
				continue
			x = e_x[i]
		elif e_stop[i] <= time:
			# Frosttuerme und Kaelte zaehlen nicht zusammen, das Staerkere gilt.
			var brake := slow[(x + 1) + (e_y[i] - GY) * GW]
			if e_chill_end[i] > time: brake = minf(brake, 1.0 - e_chill[i])
			e_t[i] += e_speed[i] * pace * brake
		var t := e_t[i]
		var y := e_y[i]
		var d := e_dir[i]
		while t >= 1.0:
			t -= 1.0
			if d < 4:
				x += MazeGrid.DX[d]
				y += MazeGrid.DY[d]
			e_from[i] = d
			d = _arrive(i, x, y)
			if d == 4 and e_from[i] == 4:
				t = 1.0
				break
		e_x[i] = x
		e_y[i] = y
		e_dir[i] = d
		e_t[i] = t
		# Je Feld eine Laengeneinheit, gezeichnet gerade von Kantenmitte zu Kantenmitte.
		# Eine Treppe wird so zur geraden Schraege, und niemand verlaesst dabei sein Feld.
		var f := e_from[i]
		var a := (1.0 - t) * 0.5
		var b := t * 0.5
		if d < 4 and f == d ^ 1:   # kehrt um: bis zur Mitte und zurueck
			a = absf(0.5 - t)
			b = 0.0
		e_cx[i] = x + 0.5 + e_ox[i] - MazeGrid.DX[f] * a + MazeGrid.DX[d] * b
		e_cy[i] = y + 0.5 + e_oy[i] - MazeGrid.DY[f] * a + MazeGrid.DY[d] * b
		if e_off[i] == 1:
			# Weggestossen: solange er liegt, neben dem Weg, danach laeuft er zurueck.
			var lies := e_stop[i] > time
			e_kx[i] += ((e_gx[i] if lies else 0.0) - e_kx[i]) * 0.25
			e_ky[i] += ((e_gy[i] if lies else 0.0) - e_ky[i]) * 0.25
			if not lies and absf(e_kx[i]) + absf(e_ky[i]) < 0.02:
				e_off[i] = 0
				e_kx[i] = 0.0
				e_ky[i] = 0.0
			e_cx[i] += e_kx[i]
			e_cy[i] += e_ky[i]
		if e_entry[i] == 0:
			entry_counter += 1
			e_entry[i] = entry_counter
		if e_entry[i] < min_entry: min_entry = e_entry[i]
		if e_under[i] == 0:         # Eingegrabene findet kein Turm
			var c := (x + 1) + (y - GY) * GW
			_next[i] = _heads[c]
			_heads[c] = i
			per_cell[c] += 1
		var depth := e_phase[i] * 100 + (ZX - x)
		if depth > deepest: deepest = depth
	return min_entry


## Gegner steht genau auf einem Feld: Zustand wechseln und naechste Richtung waehlen.
func _arrive(i: int, x: int, y: int) -> int:
	var ph := e_phase[i]
	if ph == TO_WP and x == MazeGrid.WP.x and y == MazeGrid.WP.y: ph = TO_GOAL
	e_phase[i] = ph
	var f := F_FOR_PHASE[ph]
	var c := (x + 1) + (y - MazeGrid.Y0) * MazeGrid.W
	var d := grid.dir[f][c]
	return heroes.kunst.enter(self, c, d, ph) if e_under[i] == 0 and e_type[i] != boss_type else d


## Freie Bewegung ausserhalb des Mazes: weich auf die gewollte Geschwindigkeit einschwenken.
func _walk_free(i: int) -> void:
	if fight.windup > 0.0 and e_type[i] == boss_type: return   # holt aus
	if e_jump[i] <= time:                                      # im Sprung bleibt es bei Richtung und Tempo
		e_vx[i] += (e_wx[i] - e_vx[i]) * TURN
		e_vy[i] += (e_wy[i] - e_vy[i]) * TURN
	var x := e_cx[i]
	var y := e_cy[i]
	var nx := minf(x + e_vx[i] * DT, MazeGrid.LANE_LEN - 0.5)
	var ny := base.slide(x, y, nx, y + e_vy[i] * DT)
	nx = base.slide_x
	if nx < MazeGrid.ZONE_X:
		# Hinein ins Raster, genau an der Stelle, an der er gerade ist
		var cell_y := clampi(int(ny), MazeGrid.MID - 15, MazeGrid.MID + 14)
		e_x[i] = MazeGrid.ZONE_X - 1
		e_y[i] = cell_y
		e_ox[i] = 0.0
		e_oy[i] = clampf(ny - cell_y - 0.5, -0.3, 0.3)
		e_from[i] = 1
		e_still[i] = 0
		e_dir[i] = _arrive(i, e_x[i], cell_y)
		e_t[i] = clampf(MazeGrid.ZONE_X - nx, 0.0, 0.99)
		return
	e_cx[i] = nx
	e_cy[i] = ny
	e_x[i] = int(nx)
	e_y[i] = int(ny)


## Entscheidung an der Front, alle 0,25 s: wohin will er, wo ist Platz?
func think_free(i: int) -> void:
	if e_jump[i] > time: return
	if types[e_type[i]].has("springt_m") and _leap(i): return
	if e_stop[i] > time:
		e_still[i] = 1
		e_wx[i] = 0.0
		e_wy[i] = 0.0
		return
	if stage == Stage.BUILD and e_type[i] == boss_type:
		# Gelandet: er wartet, bis alle bereit sind.
		e_still[i] = 1
		e_wx[i] = 0.0
		e_wy[i] = 0.0
		return
	var at := Vector2(e_cx[i], e_cy[i])
	var ph := e_phase[i]
	var to := Vector2.LEFT
	var still := false
	var foe := Vector2.INF
	if at.x >= MazeGrid.FRONT_START:
		if e_aggro[i] > 0 and e_aggro[i] != GAVE_UP and not (e_type[i] == boss_type and units.alive > 0): foe = heroes.list[e_aggro[i] - 1].pos
		elif e_type[i] == boss_type and units.alive > 0:
			# Er geht erst ins Maze, wenn keine eigene Einheit mehr lebt.
			var u := units.nearest_any(at)
			if u >= 0: foe = Vector2(units.x[u], units.y[u])
		elif e_foe[i] >= 0 and units.hp[e_foe[i]] > 0.0: foe = Vector2(units.x[e_foe[i]], units.y[e_foe[i]])
	var lead := minis.steer(self, i) if special[e_type[i]] == 1 and at.x >= MazeGrid.FRONT_START else Vector2.ZERO
	if lead != Vector2.ZERO: to = lead
	elif foe != Vector2.INF:
		to = foe - at
		still = to.length() <= types[e_type[i]].angriff_reichweite - 0.4
	elif e_guard[i] > 0:
		var post := e_guard[i]
		if stage != Stage.PLAY or base.list[EnemyBase.POSTS[post]].state != EnemyBase.READY: e_guard[i] = 0
		to = base.guard_spot(post, e_id[i]) - at
		still = to.length() < 1.0
	elif base.wege.at(at.x, at.y) > 0: to = base.wege.hinaus(at)
	elif at.x > MazeGrid.FRONT_END + 1:
		# Aus der breiten Base auf ganzer Breite der Lane heraus, nicht alle durch einen Punkt
		to = Vector2(MazeGrid.FRONT_END - 1, MazeGrid.MID + (at.y - MazeGrid.MID) * 0.27) - at
	var speed: float = e_speed[i] * cfg.gegner_strom.tempo
	# In der Maze-Phase rennen alle gleich schnell bis ans Maze. So ist sofort etwas los, und
	# schnelle und langsame Arten treffen zusammen ein.
	if e_type[i] == boss_type: speed = maxf(speed, cfg.bosskampf.anmarsch_tempo)
	elif not producing and foe == Vector2.INF and lead == Vector2.ZERO and e_guard[i] == 0:
		speed = maxf(speed, cfg.gegner_strom.anmarsch_tempo * cfg.gegner_strom.tempo)
	# In der Angriffsphase haelt er seinen Platz im Trupp, bis er etwas zu kaempfen hat.
	if e_troop[i] > 0 and foe == Vector2.INF and ph == TO_WP and e_guard[i] == 0 and march.troops.has(e_troop[i]):
		to = march.steer(self, i, at)
		speed = to.length()
		still = speed < 0.01
	if e_chill_end[i] > time: speed *= 1.0 - e_chill[i]
	if e_type[i] != boss_type and special[e_type[i]] == 1: speed *= minis.pace(self, i)
	to = Vector2.ZERO if still else base.around(at, to.normalized(), e_id[i])
	e_still[i] = 1 if still else 0
	if e_type[i] != boss_type and lead == Vector2.ZERO:
		crowd.look(at.x, at.y, types[e_type[i]].groesse * 0.55, 1, to, e_id[i])
		if not still: e_flank[i] = crowd.flank(e_flank[i], e_id[i], at.y)
		to = Crowd.turn(to, e_flank[i]) * speed + crowd.push
	else: to *= speed
	e_wx[i] = to.x
	e_wy[i] = to.y


## Springer: setzt ueber die vorderen Reihen hinweg mitten in die hinteren. Liefert true, wenn er springt.
func _leap(i: int) -> bool:
	var k: Dictionary = types[e_type[i]]
	if e_foe[i] < 0 or e_x[i] < MazeGrid.FRONT_START or e_stop[i] > time or time < e_jump[i] + k.springt_alle_s: return false
	var u := units.rear_of(e_cx[i], e_cy[i], k.springt_m)
	if u < 0: return false
	var way := Vector2(units.x[u] - e_cx[i], units.y[u] - e_cy[i])
	if way.length() < 4.0: return false
	e_jump[i] = time + k.sprung_s
	e_still[i] = 0
	e_troop[i] = 0
	e_foe[i] = u
	e_vx[i] = way.x / k.sprung_s
	e_vy[i] = way.y / k.sprung_s
	e_wx[i] = 0.0
	e_wy[i] = 0.0
	return true


## Wo die markierten Gegner gerade in den Feldern stehen. Ist einer tot, gilt die Markierung nicht mehr.
func _find_focus() -> void:
	for p in focus.size():
		focus_i[p] = e_id.find(focus[p]) if focus[p] > 0 else -1
		if focus[p] > 0 and focus_i[p] < 0: focus[p] = 0


## Reichweite eines Bauteils samt Karten des Besitzers
func tower_range(player: int, kind: String) -> float:
	return cfg.bauteile[kind].reichweite * (1.0 + eco.effect(self, player, "turm_reichweite"))


const FAR_V := 1 << 40


func _cells_in_range(c: Vector2i, r: float) -> PackedInt32Array:
	var key := Vector3(c.x, c.y, r)
	if _range_cells.has(key): return _range_cells[key]
	var out := PackedInt32Array()
	var n := ceili(r)
	for y in range(maxi(30, c.y - n), mini(70, c.y + n + 1)):
		for x in range(maxi(0, c.x - n), mini(MazeGrid.ZONE_X, c.x + n + 1)):
			if Vector2(x - c.x, y - c.y).length() <= r and MazeGrid.walkable_shape(x, y):
				out.append(MazeGrid.idx(x, y))
	_range_cells[key] = out
	return out


## Liefert true, wenn der Boss dabei war.
func _remove_dead() -> bool:
	var i := 0
	var boss_dead := false
	var parts_left: Array[Dictionary] = []
	while i < count:
		if e_hp[i] > 0.0:
			if e_entry[i] == 0 or e_phase[i] != TO_GOAL or e_x[i] != MazeGrid.GOAL.x or e_y[i] != MazeGrid.GOAL.y or not _leak(i): i += 1
			continue
		# Tote Spieler gehen leer aus, die Lebenden teilen deren Anteil unter sich auf.
		if heroes.alive_count() > 0:
			if gains.size() < 1600: gains.append_array([e_cx[i], e_cy[i], types[e_type[i]].gold * reward(), types[e_type[i]].xp * reward()])
			eco.kill_gold(self, types[e_type[i]].gold * reward())
			heroes.give_xp(self, types[e_type[i]].xp * reward())
		kills += 1
		if e_type[i] == boss_type: boss_dead = true
		if special[e_type[i]] == 1:
			var d := minis.died(self, i)
			if not d.is_empty(): parts_left.append(d)
		_remove(i)
	for d in parts_left: minis.scatter(self, d)
	return boss_dead


## Jemand ist bis ans Ende gekommen. Er zaehlt und ist weg, nur Boss und Mini-Bosse fangen am Eingang
## des Mazes von vorne an: Ohne sie zu besiegen gibt es keine Kerne, und das Spiel ginge nicht weiter.
## Liefert true, wenn er weg ist.
func _leak(i: int) -> bool:
	leaks += 1
	event.emit("leak", {"typ": type_keys[e_type[i]], "zahl": leaks})
	if e_type[i] != boss_type and types[e_type[i]].get("mini", 0) <= 0:
		_remove(i)
		return true
	e_phase[i] = TO_WP
	e_x[i] = MazeGrid.ZONE_X
	e_y[i] = MazeGrid.MID
	e_cx[i] = MazeGrid.ZONE_X + 0.5
	e_cy[i] = MazeGrid.MID + 0.5
	e_px[i] = e_cx[i]
	e_py[i] = e_cy[i]
	e_dir[i] = 4
	e_t[i] = 1.0
	e_entry[i] = 0
	return false


func _remove(i: int) -> void:
	var l := count - 1
	if special[e_type[i]] == 1: minis.state.erase(e_id[i])
	if i != l:
		e_id[i] = e_id[l]; e_type[i] = e_type[l]; e_hp[i] = e_hp[l]; e_max[i] = e_max[l]
		e_speed[i] = e_speed[l]; e_phase[i] = e_phase[l]; e_x[i] = e_x[l]; e_y[i] = e_y[l]
		e_dir[i] = e_dir[l]; e_t[i] = e_t[l]; e_ox[i] = e_ox[l]; e_oy[i] = e_oy[l]
		e_px[i] = e_px[l]; e_py[i] = e_py[l]; e_cx[i] = e_cx[l]; e_cy[i] = e_cy[l]
		e_entry[i] = e_entry[l]; e_aggro[i] = e_aggro[l]; e_guard[i] = e_guard[l]
		e_pow[i] = e_pow[l]; e_elite[i] = e_elite[l]; e_foe[i] = e_foe[l]
		e_from[i] = e_from[l]; e_vx[i] = e_vx[l]; e_vy[i] = e_vy[l]; e_wx[i] = e_wx[l]; e_wy[i] = e_wy[l]
		e_flank[i] = e_flank[l]; e_still[i] = e_still[l]
		e_best[i] = e_best[l]; e_chase[i] = e_chase[l]; e_rest[i] = e_rest[l]
		e_stop[i] = e_stop[l]; e_ice[i] = e_ice[l]; e_air[i] = e_air[l]; e_burn[i] = e_burn[l]; e_burn_by[i] = e_burn_by[l]; e_burn_end[i] = e_burn_end[l]; e_chill[i] = e_chill[l]; e_chill_end[i] = e_chill_end[l]; e_weak[i] = e_weak[l]; e_weak_end[i] = e_weak_end[l]
		e_off[i] = e_off[l]; e_under[i] = e_under[l]; e_stuns[i] = e_stuns[l]; e_frosts[i] = e_frosts[l]; e_shoves[i] = e_shoves[l]; e_jump[i] = e_jump[l]; e_troop[i] = e_troop[l]; e_depth[i] = e_depth[l]; e_lane[i] = e_lane[l]; e_kx[i] = e_kx[l]; e_ky[i] = e_ky[l]; e_gx[i] = e_gx[l]; e_gy[i] = e_gy[l]
	e_id.resize(l); e_type.resize(l); e_hp.resize(l); e_max.resize(l)
	e_speed.resize(l); e_phase.resize(l); e_x.resize(l); e_y.resize(l)
	e_dir.resize(l); e_t.resize(l); e_ox.resize(l); e_oy.resize(l)
	e_px.resize(l); e_py.resize(l); e_cx.resize(l); e_cy.resize(l)
	e_from.resize(l); e_vx.resize(l); e_vy.resize(l); e_wx.resize(l); e_wy.resize(l); e_flank.resize(l); e_still.resize(l)
	e_entry.resize(l); e_aggro.resize(l); e_guard.resize(l); e_pow.resize(l); e_elite.resize(l); e_foe.resize(l); e_best.resize(l); e_chase.resize(l); e_rest.resize(l); _next.resize(l)
	e_stop.resize(l); e_ice.resize(l); e_air.resize(l); e_burn.resize(l); e_burn_by.resize(l); e_burn_end.resize(l); e_chill.resize(l); e_chill_end.resize(l); e_weak.resize(l); e_weak_end.resize(l); e_kx.resize(l); e_ky.resize(l); e_gx.resize(l); e_gy.resize(l); e_off.resize(l); e_under.resize(l); e_stuns.resize(l); e_frosts.resize(l); e_shoves.resize(l); e_jump.resize(l); e_troop.resize(l); e_depth.resize(l); e_lane.resize(l)
	count = l


# --- Akte und Boss -----------------------------------------------------------

func ended() -> bool:
	return lost or won


func _start_act() -> void:
	stage = Stage.PLAY
	act_time = 0.0
	spawn_timer = cfg.gegner_strom.vorlauf_s
	_queue.clear()
	_seen.clear()
	_frac.resize(types.size())
	_frac.fill(0.0)
	units.clear()
	minis.reset()
	minis.first_in = spawn_timer
	minis.prepare(self)
	march.reset()
	base.reset(self)
	# Jeder Akt beginnt mit der Maze-Phase: das Einheiten-Upgrade ist weg, Turm-Upgrades bleiben.
	producing = false
	sweeping = false
	front_time = 0.0
	maze_waves = 0
	anchored = cfg.start.bindung > 0 and cfg.start.andocktuerme > 0
	eco.new_act()
	tuerme.shells.clear()
	tuerme.fields.clear()
	for post in range(1, EnemyBase.POSTS.size()):
		if base.list[EnemyBase.POSTS[post]].state != EnemyBase.READY: continue
		for t in _mix(int(cfg.stoersender["wache_%d" % post] if post < 3 else cfg.base.aussen_wache)):
			_spawn(t, Vector2i(base.guard_spot(post, next_id)))
			e_guard[count - 1] = post


func _update_stage(boss_dead: bool) -> void:
	match stage:
		Stage.PLAY:
			if not base.breached() or base.standing() > 0: return
			stage = Stage.WARN
			stage_left = cfg.base.boss_warnung_s
			_queue.clear()
			event.emit("boss_warnung", {"akt": act, "zeit_s": stage_left})
		Stage.WARN:
			stage_left -= DT
			if stage_left > 0.0: return
			_land()
		Stage.BUILD:
			if boss() < 0: _end_act()      # sollte er vorher schon fallen, haengt nichts
			if stage != Stage.BUILD or not eco.all_voted(): return
			stage = Stage.BOSS
			for t in _mix(int(cfg.base.boss_welle)): _spawn(t, Vector2i(LANDING.x + rng.randi_range(-12, 4), rng.randi_range(38, 61)))
			fight.begin(self)
			event.emit("boss_los", {})
		Stage.CARDS:
			stage_left -= DT
			if stage_left <= 0.0: eco.choose_rest(self)
			if eco.all_chosen(): _next_act()
		Stage.BOSS:
			if boss_dead: _end_act()
			else: fight.tick(self)


## Der Boss schlaegt ganz hinten ein, hinter den Helden. Die Explosion vernichtet alles, was dort steht, eigene Einheiten und
## Gegner. Helden fliegen zurueck in die Andocktuerme. Danach ist Ruhe, bis alle ihre Tuerme gesetzt haben.
func _land() -> void:
	stage = Stage.BUILD
	var dead := PackedVector2Array()
	for i in units.size: if units.hp[i] > 0.0: dead.append(Vector2(units.x[i], units.y[i]))
	units.clear()
	wave_kinds.clear()
	wave_players.clear()
	producing = false
	sweeping = false
	base.shells.clear()
	while count > 0:
		if types[e_type[count - 1]].get("mini", 0) > 0: eco.give_kerne(int(cfg.kerne.minibosse))
		dead.append(Vector2(e_cx[count - 1], e_cy[count - 1]))
		_remove(count - 1)
	anchored = cfg.start.bindung > 0 and cfg.start.andocktuerme > 0
	heroes.throw_back(self)
	eco.new_act()
	_spawn(boss_type, LANDING)
	fight.begin(self)
	fight.shocks.append({"at": Vector2(LANDING) + Vector2(0.5, 0.5), "r": 70.0, "dead": dead, "landung": true})
	event.emit("boss", {"akt": act, "leben": boss_hp()})


func boss() -> int:
	return e_type.find(boss_type)


func boss_hp() -> float:
	var b := boss()
	return e_hp[b] if b >= 0 else 0.0


func _end_act() -> void:
	act_end = act_factor() * growth() * hardness()
	event.emit("akt_geschafft", {"akt": act, "zeit": time, "level": heroes.list[0].level, "bauwert": part_value})
	while count > 0: _remove(count - 1)
	units.clear()
	if act >= 3:
		won = true
		event.emit("gewonnen", {"zeit": time})
		return
	if cfg.schalter.karten <= 0:
		_next_act()
		return
	# Pause ohne Gegner: jeder waehlt eine Karte, dann geht es weiter.
	stage = Stage.CARDS
	stage_left = cfg.auswahl.zeit_s
	_queue.clear()
	eco.deal(self)
	event.emit("kartenwahl", {"angebot": eco.list[0].offer.duplicate(), "zeit_s": stage_left})


## Mehr Leben durch Rolle oder Karte wirkt sofort.
func refresh_heroes() -> void:
	for h in heroes.list: if h.present(): h.hp = Heroes.max_hp(self, h)


func _next_act() -> void:
	# Ein starkes Team bekommt etwas staerkere Gegner, ein schwaches etwas schwaechere.
	var expected := Fest.power(1.0 + cfg.held.schaden_je_level, heroes.average_level() - cfg.akte["level_%d" % act])
	act_adapt = clampf(1.0 + cfg.akte.anpassung * (expected - 1.0), 0.85, 1.15)
	act += 1
	act_floor = act_end / hardness()
	_start_act()
	event.emit("akt", {"akt": act, "anpassung": act_adapt})

