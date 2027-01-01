extends Node3D
## Ansicht und Eingabe. Liest nur aus der Simulation und schickt ihr Befehle.

const C_BG := Color("0b0e14")
const EDGE := 10               # Breite des Randes in Bildpunkten
const EDGE_OUT := 60
static var ZOOM_NEAR: float:
	get: return Regler.w.k_min
const ZOOM_LANE := 45.0         # weiter hinaus geht es nicht: das ganze Feld in der Hoehe und gut ein Viertel mehr
const ZOOM_BASE := 142.0       # dasselbe an der breiten Base des Gegners
const ZOOM_START := 17.0       # nah am eigenen Helden
const DREH := 0.006            # je Bildpunkt mit gehaltenem Mausrad
const ZOOM_IN := 0.9           # je Raste am Mausrad
const ZOOM_OUT := 1.1
const GRUND := ["mauer", "geschuetz"]     # von Anfang an frei
const TOWER_SIZE := 1.4       # Die Tuerme am Eingang stehen auf 3 x 3 Feldern
const BUILDING_NAMES := {"stoersender": "Störsender", "spawner": "Spawner", "turm": "Abwehrturm", "moerser": "Mörser"}
const LATER := Color(1.0, 0.8, 0.25)   # Vorschau fuer alles, was vorgemerkt wird
const SALVO := 3               # so viele Leuchtspuren zeigt jeder Schuss des Helden

const DUSK_S := 75.0           # so lange (s) dauert es hoechstens von der Nacht zum Tag
var _day := 0.0                # Tageslicht, 0 bis 1. Regler.tag folgt in kleinen Stufen

var sim: Sim
var log_file: GameLog
var cfg: Dictionary
var own_cfg: Dictionary        # eigene Werte, im Mehrspieler gelten die des Hosts
var acc := 0.0
var netz := Netz.new()
var router := Router.new()
var me := 0                    # eigene Spielernummer
var playing := false           # false = Hauptmenue oder Lobby
var menu: Menue
var ober: Oberflaeche
var team_rows: Array[Dictionary] = []     # je Spieler: wie lange "braucht Gold!" noch steht
var marks: Array[Dictionary] = []
var halt_wait := 0.0           # so lange auf die Antwort zur eigenen Pause warten
var halt_want := false
var is_client: bool:
	get: return netz.mode == Netz.Mode.CLIENT

var tool_name := ""            # Bauteil, "abreissen" oder ""
var hover := Vector2i(-1, -1)
var hover_pos := Vector2(-999, -999)
var drag_from := Vector2i(-1, -1)   # hier begann die Linie, x < 0 = es wird nicht gezogen
var drag_to := Vector2i(-1, -1)
var _line_key := []
var _line_cells: Array[Vector2i] = []
var plan: Baulinie             # was beim Loslassen passiert
var aiming := false            # Q wird gehalten oder die Kachel wurde angeklickt
var aim_key := KEY_Q          # wofuer: Q oder die Atombombe auf R
var aim_click := false         # angeklickt: der naechste Linksklick wirft
var hover_reason := ""
var hover_timer := 0.0

var cam: Camera3D
var focus := Vector3(40, 0, 52)
var zoom := 48.0
var dreh := 0.0                # so weit ist die Kamera um das Bild gedreht, 0 = Blick nach Norden
var _dreht := false            # Mausrad gehalten
var _gerade := false           # Doppelklick aufs Mausrad: dreht sich von selbst zurueck

var grafik: Grafik
var buildings: Array[Node3D] = []      # 0 = Stoersender, Reihenfolge wie in EnemyBase
var building_mats: Array[ShaderMaterial] = []
var building_bars: Array[Lebensbalken] = []
var building_seen := PackedFloat32Array()
var jammer_views := {}                 # Nummer des Gebaeudes -> Heilturm
var tunnels: Array[TunnelBild] = []
var choice_panel: PanelContainer      # Rolle am Anfang, Karte nach jedem Boss
var choice_title: Label
var choice_box: HBoxContainer
var choices: Array[Callable] = []
var stege: Array[MultiMeshInstance3D] = []         # Tuer, Leiter, beides noch einmal schraeg
var knoten: Array[MultiMeshInstance3D] = []        # Eckpfeiler, Endpfeiler, Kranz fuer Tuerme an Ecken
var hoehen := {}                                  # Bauteil -> Hoehe des Modells
var formen := {}                                  # Feld -> [Form, Drehung], siehe Mauerform
var part_views := {}           # Bauteil -> [Koerper, Kopf oder null]
var part_lists := {}           # Bauteil -> Felder
var frost_fields: MultiMeshInstance3D
var tower_fx: TurmBild
var hero_fx: HeldEffekte
var wahl: Heldenwahl            # vor der Runde: wer spielt welchen Helden
var auto_held := ""             # wird ohne Nachfrage gewaehlt und bestaetigt, fuer Tests
var unit_fx: EinheitenBild
var line_tools := {}           # Turmlinie -> zuletzt gewaehltes Bauteil
var tool_dir := -1             # Richtung fuer neue Laser, -1 = von selbst
var aim_seen := Vector3i(-1, -1, -1)   # Feld und Viertel, nach denen tool_dir zuletzt gesetzt wurde
var beam_show: StrahlVorschau
var alpha := 0.0               # so weit ist das Bild zwischen zwei Rechenschritten
var lift := 0.0                # so hoch schaut die Kamera, solange sie dem fliegenden Helden folgt
var riding := false            # die Kamera begleitet gerade den eigenen Flug
var route_dots: MultiMeshInstance3D
var preview_dots: MultiMeshInstance3D
var hero_views: Array[HeldenBild] = []
var goal_ring: MeshInstance3D
var reach_ring: MeshInstance3D
var follow := false
var steered := Vector2.ZERO    # WASD: zuletzt geschickte Laufrichtung
var cursor := Mauszeiger.new()
var cursor_wait := 0.0
var direct := false            # diese Runde begann direkt in Phase 2, bleibt beim Neustart so
var wasd: bool:                # Steuerung mit WASD statt mit der Maus, stellt jeder fuer sich ein
	get: return menu.wasd()
var numbers: Zahlen
var alt_view: AltAnsicht
var mehr_an := false           # Alt schaltet um: Leben der Gegner und kleine Zahlen
var _alt_allein := false       # nur Alt fuer sich, nicht Alt+Tab oder Alt mit der Maus
var mehr: bool:
	get: return playing and not menu.visible and mehr_an
var mark_ring: MeshInstance3D  # Gegner, auf den alle eigenen Tuerme zielen
var mark_tip: MeshInstance3D
var _rechts_auf := 0           # Gegner unter dem letzten Rechtsklick, fuer den doppelten
var klang := Klang.new()
var income_seen := 0.0         # Gold der eigenen Arbeiter, das schon als Zahl zu sehen war
var income_wait := 0.0
var boss_view: BossBild
var fog: NebelBild
var mini_view: MiniBild
var mortar_view: MoerserBild
var price_tag: Preisschild
var salvos: Array[Array] = []  # laufende MG-Salven: von, nach, Nummer des Helden, noch uebrig
var plan_boxes: MultiMeshInstance3D
var aim_disc: MeshInstance3D
var aim_ring: MeshInstance3D
var foe_ring: MeshInstance3D
var ghost: MeshInstance3D
var ghost_range: MeshInstance3D
var ring: MeshInstance3D
var seen_parts := -1
var seen_marks := -1
var raster: Bauraster
var mark_view: Vormerkbild

var ui_msg: Label
var dev_panel: PanelContainer
var dev_box: VBoxContainer
var sliders := {}              # Pfad -> Regler
var over_panel: PanelContainer
var over_text: Label
var msg_left := 0.0
var ui_pause: Label
var ui_root: Control
var hud: Control               # alles, was nur waehrend der Runde zu sehen ist
var over_button: Button
var mark_nodes: Array[Node3D] = []
var auto_start := 0
var select_panel: Control
var select_box: MeshInstance3D
var selected := Vector2i(-1, -1)
var gruppe: Array[Vector2i] = []       # Doppelklick: alle eigenen Tuerme dieser Art, der angeklickte ist dabei
var group_boxes: MultiMeshInstance3D


func _ready() -> void:
	Regler.lade()
	own_cfg = GameConfig.load_all()
	cfg = own_cfg
	sim = Sim.new(cfg)         # steht still hinter dem Menue
	add_child(klang)           # vor der Oberflaeche, damit er ihre Knoepfe kennt
	_build_world()
	_build_ui()
	price_tag = Preisschild.new()
	ui_root.add_child(price_tag)
	_build_menu()
	_use(sim)
	hud.hide()
	menu.show_main()
	_read_arguments()


## Zum Testen ohne Menue: -- --allein | --host [--start 3] | --join 127.0.0.1 [--name Anna] [--held ghost]
func _read_arguments() -> void:
	var a := OS.get_cmdline_user_args()
	var n: String = a[a.find("--name") + 1] if "--name" in a else menu.player_name()
	if "--held" in a: auto_held = a[a.find("--held") + 1]
	direct = "--direkt" in a
	if "--allein" in a: restart()
	elif "--host" in a:
		_host(n)
		if "--start" in a: auto_start = int(a[a.find("--start") + 1])
	elif "--join" in a: _join(n, a[a.find("--join") + 1])


func _notification(what: int) -> void:
	# Fenster gewechselt: das Loslassen der Taste kommt dann nie an.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: aiming = false


## Im Menue umgestellt, auch mitten in der Runde
func _on_controls_changed() -> void:
	follow = wasd
	aiming = false
	cursor_wait = 0.0


## Lautstaerke im Menue oder mit M geaendert
func _on_sound_changed() -> void:
	for b: String in Menue.TON: klang.stelle(b, menu.volume(b))
	klang.stumm(menu.muted())


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
	netz.close()
	router.close()


# --- Runde beginnen und verlassen --------------------------------------------

func multi() -> bool:
	return netz.mode != Netz.Mode.OFF


func _build_menu() -> void:
	menu = Menue.new()
	ui_root.add_child(menu)
	menu.setup(self)
	menu.solo.connect(func(d: bool) -> void: direct = d; restart())
	menu.host.connect(_host)
	menu.join.connect(_join)
	menu.start.connect(func(d: bool) -> void: direct = d; _set_grade(); _set_options(); netz.start(own_cfg.duplicate(true)))
	menu.restart.connect(restart)
	menu.leave.connect(_to_menu)
	menu.resume.connect(menu.hide)
	menu.controls_changed.connect(_on_controls_changed)
	menu.sound_changed.connect(_on_sound_changed)
	menu.grade_changed.connect(_set_grade)
	_on_sound_changed()
	netz.started.connect(func(s: Sim) -> void: _begin(s, netz.fresh))
	netz.closed.connect(_to_menu)
	netz.lobby_changed.connect(_lobby)
	router.done.connect(func(ip: String) -> void:
		if Router.reachable(ip): menu.router_text = "=" + ip
		elif ip == "": menu.router_text = "Für Mitspieler über das Internet: Dein Router öffnet den Port nicht von selbst. Gib dort UDP %d für diesen PC frei." % Netz.PORT
		else: menu.router_text = "Dein Internetanschluss lässt keine direkten Verbindungen zu. Über das Internet geht es dann nur, wenn ein anderer hostet oder ihr ein VPN wie Tailscale benutzt."
		_lobby())


## Die Schwierigkeit aus dem Menue gilt ab der naechsten Runde.
func _set_grade() -> void:
	own_cfg.spiel.schwierigkeit = menu.grade()
	netz.set_grade(menu.grade())


## Direkt in Phase 2 heisst auch: aufgeteilte Base. Jede Runde beginnt mit einfachem Tempo.
func _set_options() -> void:
	own_cfg.schalter.geteilte_base = 1 if direct else 0
	own_cfg.spiel.direkt = 1 if direct else 0
	own_cfg.spiel.tempo = 1.0
	own_cfg.spiel.heldenwahl = 1


func _host(player_name: String) -> void:
	var why := netz.host(player_name)
	if why != "":
		menu.show_main(why)
		return
	if menu.router_text == "": menu.router_text = "Internetadresse wird gesucht ..."
	router.open(Netz.PORT)
	_lobby()


func _join(player_name: String, address: String) -> void:
	var why := netz.join(player_name, address)
	if why != "": menu.show_main(why)
	else: menu.show_wait(netz.address)


func _lobby() -> void:
	if playing or not multi():
		if playing and multi(): _name_heroes()
		return
	menu.show_lobby(netz.names, netz.me, netz.mode == Netz.Mode.HOST, netz.grade)
	if auto_start > 0 and netz.names.size() >= auto_start: menu.start.emit.call_deferred(direct)


func _to_menu(message := "") -> void:
	netz.close()
	playing = false
	cfg = own_cfg
	_close_choice()
	over_panel.hide()
	hud.hide()
	menu.show_main(message)


## Startet ohne Nachfrage neu.
func restart() -> void:
	if is_client: say("Neu starten kann nur der Host")
	elif multi(): netz.start(cfg.duplicate(true))
	else:
		_set_grade()
		_set_options()
		_begin(Sim.new(own_cfg), true)


## F5: erst nachfragen
func ask_restart() -> void:
	if is_client: say("Neu starten kann nur der Host")
	else: menu.ask_restart(multi(), false)


## Uebernimmt eine Simulation. new_round = false: nur der Stand wurde vom Host ersetzt.
func _begin(s: Sim, new_round: bool) -> void:
	var was := playing
	playing = true
	_use(s)
	menu.hide()
	hud.show()
	if new_round or not was:
		log_file = GameLog.new(sim, me)
		focus = _hero_focus()
		zoom = ZOOM_START
		dreh = 0.0
		_gerade = false
		follow = false
		over_panel.hide()
		grafik.clear_splats()
		set_tool("")
		_fill_dev()
	else: log_file.follow(sim)
	_daylight(0.0, true)
	_offer_choice()
	wahl.gesendet = false
	if sim.ended(): _show_over(sim.won)


func _use(s: Sim) -> void:
	if sim and sim.event.is_connected(_on_event): sim.event.disconnect(_on_event)
	sim = s
	me = netz.me
	cfg = sim.cfg
	cfg.ansicht = own_cfg.ansicht     # Kamera und Schatten stellt jeder fuer sich ein
	grafik.sim = sim
	grafik.seitenwege(sim.base.wege.on)
	fog.wege(sim.base.wege.on)
	sim.event.connect(_on_event)
	acc = 0.0
	seen_parts = -1
	seen_marks = -1
	salvos.clear()
	tower_fx.clear()
	hero_fx.clear()
	unit_fx.clear()
	mini_view.clear()
	mortar_view.clear()
	klang.leere()
	line_tools.clear()
	numbers.clear()
	income_seen = sim.eco.list[me].from_workers
	aiming = false
	steered = sim.heroes.list[me].steer
	_stop_drag()
	marks.clear()
	for m in mark_nodes: m.queue_free()
	mark_nodes.clear()
	select(Vector2i(-1, -1))
	_build_heroes()
	_build_team()


## Zeigt, was gerade zu waehlen ist: die Rolle, eine Karte oder nichts.
func _offer_choice() -> void:
	var a := sim.eco.list[me]
	if a.role == "" and sim.eco.roles: _offer_roles()
	elif not a.offer.is_empty(): _offer_cards(a.offer)
	else: _close_choice()


## Jede Eingabe geht hier durch: allein direkt an die Simulation, sonst ueber den Host.
func send(cmd: Dictionary) -> void:
	cmd.player = me
	if multi(): netz.send(cmd)
	else: sim.submit(cmd)


# --- Ablauf ------------------------------------------------------------------

func _process(delta: float) -> void:
	netz.poll(delta)
	if not playing:
		zoom = 48.0
		dreh = 0.0
		focus = Vector3(110 - 75 * cos(Time.get_ticks_msec() / 20000.0), 0, 50)
		_place_camera()
		grafik.frame(1.0, delta)
		klang.bild(delta, focus, zoom, 0, false)
		cursor.show_kind("laufen")
		return
	_halt(delta)
	_steer_hero()
	_camera(delta)
	klang.bild(delta, focus, zoom, sim.act, sim.running())
	alpha = netz.alpha if multi() else clampf(acc / Sim.DT, 0, 1)
	# Ueber einem Knopf losgelassen: nichts bauen
	if drag_from.x >= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _stop_drag()
	_hover(delta)
	_update_cursor(delta)
	var n := netz.advance(delta * cfg.spiel.tempo) if multi() else _advance_alone(delta)
	if n > 0:
		log_file.update()
		grafik.draw_enemies()
		grafik.draw_own()
		_draw_shots()
	grafik.sun.shadow_enabled = cfg.ansicht.schatten > 0
	Grafik.unit_scale = Grafik.GRUNDMASS * cfg.ansicht.get("einheiten_mass", 1.0)
	_daylight(delta)
	_fade_route(delta)
	alpha = netz.alpha if multi() else clampf(acc / Sim.DT, 0, 1)
	grafik.frame(alpha, delta * cfg.spiel.tempo if sim.running() else 0.0)
	if seen_parts != sim.parts_version:
		seen_parts = sim.parts_version
		_draw_parts()
		seen_marks = -1
		hover_timer = 0.0
		_keep_selection()
	if seen_marks != sim.queue.version:
		seen_marks = sim.queue.version
		mark_view.draw(sim, multi())
		hover_timer = 0.0
	_draw_front(delta)
	_draw_heroes(delta)
	_draw_aim()
	if sim.selecting and auto_held != "" and not hero().fest and sim.time == 0.0 and not wahl.gesendet:
		wahl.gesendet = true
		send({"type": "held_wahl", "held": auto_held})
		send({"type": "held_fest", "an": true})
	boss_view.frame(sim, delta)
	fog.frame(sim.defending(), delta)
	tower_fx.frame(sim, alpha, delta if sim.running() else 0.0)
	hero_fx.frame(sim, alpha, delta if sim.running() else 0.0)
	unit_fx.frame(sim, alpha, delta if sim.running() else 0.0)
	mini_view.frame(sim, alpha, delta if sim.running() else 0.0)
	mortar_view.frame(sim, alpha, delta if sim.running() else 0.0)
	var quake := maxf(maxf(maxf(boss_view.shake, hero_fx.shake), tower_fx.shake), maxf(mini_view.shake, mortar_view.shake))
	if quake > 0.0: cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012 * zoom * quake * quake
	numbers.alles = mehr
	sim.show_hits = mehr
	alt_view.frame(sim, mehr, alpha, zoom)
	numbers.frame(delta, focus, zoom)
	price_tag.follow(get_viewport().get_mouse_position())
	_show_income(delta)
	_draw_marks(delta)
	_update_ui(delta)


## Nacht in der Verteidigung. Ruecken die Kerne fuer die Angriffsphase naeher, daemmert es langsam bis zum hellen
## Tag. Beginnt sie frueher, geht der Rest schnell. Kurz bevor der Boss landet, wird es schlagartig dunkel.
## Nur Ansicht. sofort = ohne Uebergang
func _daylight(delta: float, sofort := false) -> void:
	var ziel := 0.0
	var secs: float = Regler.w.d_ab
	if not playing: pass
	elif sim.stage == Sim.Stage.WARN: secs = 1.8
	elif sim.attacking():
		ziel = 1.0
		secs = Regler.w.d_auf
	elif sim.defending():
		# Innerhalb einer Verteidigung wird es nur heller, nie wieder dunkler.
		ziel = maxf(Regler.tag, smoothstep(0.45, 1.0, sim.eco.phase_near(sim))) if not sofort else smoothstep(0.45, 1.0, sim.eco.phase_near(sim))
		secs = DUSK_S
	if sofort: _day = ziel
	elif sim.running() or not playing: _day = move_toward(_day, ziel, delta * (cfg.spiel.tempo if playing else 1.0) / secs)
	if not sofort and absf(_day - Regler.tag) < 0.004 and (_day != ziel or Regler.tag == ziel): return
	Regler.tag = _day
	Regler.mische()
	grafik.regler_an()


func _advance_alone(delta: float) -> int:
	if not sim.running():
		if not sim.ended(): sim.flush()      # In der Pause darf gebaut werden.
		return 0
	acc += delta * cfg.spiel.tempo
	var n := 0
	while acc >= Sim.DT and n < 10:
		acc -= Sim.DT
		n += 1
		var t0 := Time.get_ticks_usec()
		sim.tick()
		log_file.tick_ms = maxf(log_file.tick_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	if n == 10: acc = 0.0
	return n


func _show_over(won: bool) -> void:
	over_text.text = ("Gewonnen!\n\nDer Boss von Akt 3 ist besiegt." if won else "Verloren") + "\nZeit: %s   Besiegt: %d   Leaks: %d" % [_clock(sim.clock()), sim.kills, sim.leaks]
	over_button.text = "Der Host kann neu starten" if is_client else "Neu starten (F5)"
	over_button.disabled = is_client
	over_panel.show()


func _name_of(p: int) -> String:
	return netz.names[p] if p >= 0 and p < netz.names.size() else "Spieler %d" % (p + 1)


## Von den Mitspielern wird nur gemeldet, was man sonst nirgends sieht.
func _on_mate_event(kind: String, who: int, data: Dictionary) -> void:
	var n := _name_of(who)
	match kind:
		"spieler_weg": say("%s ist weg. Das Gold wurde aufgeteilt, die Bauteile gehören jetzt allen." % n, 7)
		"spieler_zurueck": say("%s ist wieder da" % n, 4)
		"abgerissen", "ersetzt": if data.besitzer == me and data.gold > 0: numbers.add("gold", Vector2(data.feld) + Vector2(0.5, 0.5), data.gold, 1.0)
		"gold_bitte": if who < team_rows.size(): team_rows[who].asked = 8.0
		"gold_geschenkt": if data.an == me: say("%s schickt dir %d Gold" % [n, data.gold], 5)


func _on_event(kind: String, data: Dictionary) -> void:
	var who: int = data.get("spieler", me)
	klang.ereignis(sim, kind, data, who == me)
	if kind == "markiert": _mark(who, data)
	ober.ansage.ereignis(kind, data, who == me, cfg)
	if kind == "helden_gewaehlt":
		_build_heroes()
		_build_team()
		focus = _hero_focus()
	if kind == "held_gelandet": _landed(who, data.im_turm)
	if kind == "teleport":
		var from: int = data.nummer - 1 + (0 if data.in_base else 2)
		for t: int in [from, (from + 2) % 4]: tunnels[t].flash(grafik)
		hero_views[who].place(sim.heroes.list[who])
	if who != me:
		_on_mate_event(kind, who, data)
		return
	match kind:
		"spieler_zurueck", "kartenwahl": _offer_choice()
		"karte", "rolle": _close_choice()
		"bau_verweigert": if not Ansage.zeigt(data.grund): say(data.grund)
		"ersetzt":
			if data.kosten < 0: numbers.add("gold", Vector2(data.feld) + Vector2(0.5, 0.5), -data.kosten, 1.0)
		"abgerissen": if data.besitzer == me: numbers.add("gold", Vector2(data.feld) + Vector2(0.5, 0.5), data.gold, 1.0)
		"upgrade":
			seen_parts = -1       # Reichweiten neu zeichnen
			ober.bau.gekauft(data.teil, data.bauteil)
		"stoersender_eingenommen", "stoersender_verloren": _blasts(sim.base.list[0 if data.nummer == 1 else EnemyBase.SECOND].mid, 6)
		"stoersender_aufgebaut": for b: int in jammer_views: _blasts(sim.base.list[b].mid, 4)
		"gebaeude_zerstoert": _blasts(sim.base.list[data.nummer].mid, 5)
		"teleport": focus = Vector3(hero().pos.x, 0, hero().pos.y)
		"einheiten_frei", "boss":
			ober.bau.neue_phase()
			riding = hero_views[me].visible
		"held_gelandet":
			riding = false
			follow = wasd and not data.im_turm
		"akt":
			for p in hero_views.size(): hero_views[p].place(sim.heroes.list[p])
			seen_parts = -1
		"gewonnen":
			_show_over(true)
		"verloren":
			_show_over(false)


## Aufprall nach dem Flug: Staubring, im Turm dazu Funken
func _landed(who: int, home: bool) -> void:
	var at := _hero_at(sim.heroes.list[who])
	for i in 18:
		var d := Vector2.from_angle(TAU * i / 18.0 + randf() * 0.2)
		grafik.puff(false, at + Vector3(0, 0.15, 0), Vector3(d.x * 3.2, randf_range(0.2, 0.9), d.y * 3.2), 0.0, randf_range(0.5, 0.9), 0.5, 1.4, Color(0.42, 0.38, 0.34, 0.5))
		if home and i % 2 == 0: grafik.puff(true, at + Vector3(0, 0.2, 0), Vector3(d.x * 4.0, randf_range(1.5, 4), d.y * 4.0), 12.0, 0.5, 0.25, 0.08, Color(0.5, 0.85, 1.0, 1.0))
	if who == me: boss_view.shake = maxf(boss_view.shake, 0.6 if home else 0.3)


func _blasts(at: Vector2, n: int) -> void:
	for i in n: _blast(at + Vector2(randf_range(-2, 2), randf_range(-2, 2)))


## Kurze Antwort auf etwas, das nicht ging
func say(t: String, secs := 3.0) -> void:
	ui_msg.text = t
	msg_left = secs


# --- Eingabe -----------------------------------------------------------------

func _camera(delta: float) -> void:
	_dreht = _dreht and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	var v := Vector3.ZERO
	if Input.is_key_pressed(KEY_UP): v.z -= 1
	if Input.is_key_pressed(KEY_DOWN): v.z += 1
	if Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if not steers():
		var k := _wasd_keys() if not menu.visible and not _typing() else Vector2.ZERO
		v = (v + Vector3(k.x, 0, k.y)).clamp(-Vector3.ONE, Vector3.ONE)
	if not wasd and v == Vector3.ZERO and not _dreht: v = _edge_push() * cfg.ansicht.rand_tempo
	# Leertaste gehalten: die Kamera haengt am Helden, danach bleibt sie dort stehen.
	var hold := Input.is_key_pressed(KEY_SPACE) and not menu.visible
	if hold: v = Vector3.ZERO
	if v != Vector3.ZERO:
		follow = false
		riding = false
	if steers() and steered != Vector2.ZERO: follow = true
	focus += v.rotated(Vector3.UP, dreh) * delta * zoom
	if _gerade:
		dreh = lerp_angle(dreh, 0.0, 1 - exp(-10 * delta))
		if absf(dreh) < 0.002:
			dreh = 0.0
			_gerade = false
	riding = riding and hero().state == Heroes.State.FLYING
	if follow or hold or riding: focus = focus.lerp(_hero_focus(), 1 - exp(-(7.0 * maxf(1.0, cfg.spiel.tempo) if riding else 12.0) * delta))
	lift = lerpf(lift, hero_views[me].position.y * 0.7 if riding else 0.0, 1 - exp(-5 * delta))
	zoom = maxf(zoom, ZOOM_NEAR)
	var far := zoom_far(focus.x)
	if zoom > far: zoom = lerpf(zoom, far, 1 - exp(-6 * delta))
	_place_camera()


## Laeuft der eigene Held gerade mit WASD? In der Verteidigung steht er im Turm, dann bewegen die Tasten die Kamera.
func steers() -> bool:
	return wasd and not sim.anchored


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


## Blickwinkel in Grad: nah flach wie auf dem Schlachtfeld, weit weg steil von oben zum Bauen
static func cam_angle(z: float) -> float:
	return lerpf(Regler.w.k_nah, Regler.w.k_fern, smoothstep(0.0, 1.0, clampf(log(maxf(z, 12.0) / 12.0) / log(Regler.w.k_voll / 12.0), 0.0, 1.0)))


## So weit darf die Kamera hier hinaus: Die Lane ist schmal, die Base des Gegners mehr als dreimal so breit.
static func zoom_far(x: float) -> float:
	return lerpf(ZOOM_LANE, ZOOM_BASE, smoothstep(150.0, 205.0, x))


## Eine Raste am Mausrad
static func zoom_step(z: float, out: bool, far := ZOOM_LANE) -> float:
	return minf(maxf(far, z), z * ZOOM_OUT) if out else maxf(ZOOM_NEAR, z * ZOOM_IN)


func _hero_focus() -> Vector3:
	var p := hero_views[me].position
	return Vector3(p.x, 0, p.z)


## Gedrueckte Tasten WASD nach ihrer Lage auf der Tastatur
func _wasd_keys() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S): v.y += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	return v


## WASD bewegt den Helden. Geschickt wird nur, wenn sich die Richtung aendert.
func _steer_hero() -> void:
	var dir := _wasd_keys().normalized() if steers() and not menu.visible and not _typing() and not sim.ended() else Vector2.ZERO
	# Gelaufen wird, wie man es im Bild sieht. In Stufen, sonst ginge beim Drehen in jedem Bild ein Befehl hinaus.
	if dir != Vector2.ZERO: dir = dir.rotated(-snappedf(dreh, 0.1)).normalized()
	if dir.is_equal_approx(steered): return
	steered = dir
	send({"type": "held_lauf", "dir": dir})


func _place_camera() -> void:
	focus.x = clampf(focus.x, 0, 240)
	# Neben der schmalen Lane ist nur Leere.
	var half := lerpf(17.0, 50.0, smoothstep(165.0, 195.0, focus.x))
	if sim.base.wege.on: half = maxf(half, lerpf(17.0, 42.0, smoothstep(68.0, 84.0, focus.x)))
	focus.z = clampf(focus.z, MazeGrid.MID - half, MazeGrid.MID + half)
	var w := deg_to_rad(cam_angle(zoom))
	var at := focus + Vector3(0, lift, 0)
	cam.position = at + Vector3(0, sin(w), cos(w)).rotated(Vector3.UP, dreh) * zoom
	klang.rechts = Vector2(cos(dreh), -sin(dreh))
	for b in building_bars: b.rotation.y = dreh
	cam.look_at(at)
	# Von oben sieht man die Hoehe kaum, sie verdeckt nur die Gassen: Bauten werden beim Herauszoomen niedriger
	cam.fov = Regler.w.k_fov
	var flach: float = 1.0 - Regler.w.k_flach * smoothstep(25.0, 50.0, zoom)
	for k: String in part_views:
		for n: Node3D in part_views[k]: if n: n.scale.y = flach
	for n in stege + knoten: n.scale.y = flach


## Maus am Bildschirmrand schiebt die Kamera, in den Ecken schraeg. Im Fenster zaehlt auch
## ein schmaler Streifen ausserhalb, sonst rutscht die Maus zu leicht ueber den Rand.
func _edge_push() -> Vector3:
	var w := get_window()
	if not w.has_focus(): return Vector3.ZERO
	var m := DisplayServer.mouse_get_position() - w.position
	if not Rect2i(Vector2i.ZERO, w.size).grow(EDGE_OUT).has_point(m): return Vector3.ZERO
	var v := Vector3.ZERO
	if m.x < EDGE: v.x = -1
	elif m.x >= w.size.x - EDGE: v.x = 1
	if m.y < EDGE: v.z = -1
	elif m.y >= w.size.y - EDGE: v.z = 1
	return v


func toggle_fullscreen() -> void:
	var w := get_window()
	var full := w.mode != Window.MODE_FULLSCREEN
	w.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
	# Im Vollbild bleibt die Maus auf diesem Bildschirm, auch mit zweitem Monitor.
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if full else Input.MOUSE_MODE_VISIBLE
	menu.fullscreen_changed(full)


func _hover(delta: float) -> void:
	var m := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(m)
	var ray := cam.project_ray_normal(m)
	var over_ui := get_viewport().gui_get_hovered_control() != null
	if ray.y < -0.01 and not over_ui:
		var p := from - ray * (from.y / ray.y)
		hover_pos = Vector2(p.x, p.z)
	else:
		hover_pos = Vector2(-999, -999)
	var c := Vector2i(floori(hover_pos.x), floori(hover_pos.y))
	# Gebaut und abgerissen wird immer, wo die Maus auf den Boden zeigt, egal was davor aufragt.
	if tool_name != "" and drag_from.x < 0: _aim_beam(c)
	if drag_from.x >= 0 and hover_pos.x > -900: drag_to = c.clamp(MazeGrid.MAZE.position, MazeGrid.MAZE.end - Vector2i.ONE) if c != drag_from else c
	hover_timer -= delta
	if c != hover or hover_timer <= 0.0:
		hover = c
		hover_timer = 0.2
		_draw_preview()


## Rechtsklick bricht das Ziehen und Zielen ab, auch wenn die Maus gerade ueber einer Platte steht.
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.keycode == KEY_ALT:
		if ev.pressed and not ev.echo: _alt_allein = true
		elif not ev.pressed:
			if _alt_allein and playing and not menu.visible and get_window().has_focus(): mehr_an = not mehr_an
			_alt_allein = false
	elif (ev is InputEventKey or ev is InputEventMouseButton) and ev.pressed: _alt_allein = false
	# Vollbild geht ueberall, auch im Hauptmenue und in jeder Auswahl.
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F11:
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed): return
	if drag_from.x < 0 and not aiming: return
	_stop_drag()
	aiming = false
	get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if not playing or menu.visible:
		if playing and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE: menu.back()
		return
	if sim.selecting:
		if ev is InputEventKey and ev.pressed and not ev.echo: wahl.taste(ev.keycode)
		return
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _over_window(): pass
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = zoom_step(zoom, false)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = zoom_step(zoom, true, zoom_far(focus.x))
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			if ev.pressed:
				_hover(0.0)
				if ev.double_click and _mark_foe(): return
				_right_click()
		elif ev.button_index == MOUSE_BUTTON_MIDDLE:
			_dreht = ev.pressed
			if ev.pressed: _gerade = ev.double_click
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_hover(1.0)
				if aiming and aim_click:
					_throw()
					aiming = false
				elif tool_name == "":
					ober.bau.schliesse()
					var c := _pick_part()
					select(c, ev.double_click and c.x >= 0)
				elif hover_pos.x > -900:
					drag_from = hover
					drag_to = hover
					_draw_preview()
			elif drag_from.x >= 0:
				_hover(1.0)
				_finish_drag()
	elif ev is InputEventMouseMotion:
		# Losgelassen, waehrend die Maus ueber einem Knopf stand
		if not ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE: _dreht = false
		if _dreht and not _gerade: dreh = wrapf(dreh - ev.relative.x * DREH, -PI, PI)
	elif ev is InputEventKey and not ev.pressed:
		if ev.keycode == aim_key and aiming:
			_throw()
			aiming = false
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if choice_panel.visible and ev.keycode >= KEY_1 and ev.keycode < KEY_1 + choices.size():
			choices[ev.keycode - KEY_1].call()
			return
		match ev.keycode:
			KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: ober.bau.taste(Baumenue.TASTEN.find(ev.keycode))
			KEY_B: if cfg.schalter.arbeiter > 0: _buy_worker()
			KEY_R:
				if not Heroes.aims_ultimate(hero()): go_ultimate()
				elif hero().ready() and hero().ult <= 0.0 and hero().cd_ult <= 0.0 and not sim.ended(): _start_aim(KEY_R, false)
			KEY_V: _upgrade_selected()
			KEY_Z: _next_target()
			KEY_U: ober.naechstes.taste("U")
			KEY_H: ober.bau.hebe()
			KEY_G: if not ober.naechstes.taste("G") and not ober.bau.neu().is_empty(): ober.bau.druecke(Baumenue.PLUS)
			KEY_X, KEY_DELETE:
				if selected.x >= 0: _sell_selected()
				else: set_tool("abreissen")
			KEY_Q:
				if hero().ready(): _start_aim(KEY_Q, false)
			KEY_E: go_berserk()
			KEY_C, KEY_SPACE:
				focus = _hero_focus()
				if steers(): follow = true
			KEY_F: follow = not follow
			KEY_T: _send_mark()
			KEY_ESCAPE:
				if drag_from.x >= 0 or aiming:
					_stop_drag()
					aiming = false
					return
				if tool_name == "" and selected.x < 0 and ober.bau.offen == "": open_menu()
				ober.bau.schliesse()
				set_tool("")
				select(Vector2i(-1, -1))
			KEY_M:
				menu.toggle_mute()
				say("Ton aus. M schaltet ihn wieder ein" if menu.muted() else "Ton an", 2)
			KEY_F1: dev_panel.visible = not dev_panel.visible
			KEY_F5: ask_restart()
			KEY_PLUS, KEY_KP_ADD: set_speed(sim.speeds[me] + 1)
			KEY_MINUS, KEY_KP_SUBTRACT: set_speed(sim.speeds[me] - 1)


## Steht die Maus ueber einem Fenster mit eigenem Inhalt? Dann zoomt das Mausrad nicht die Karte.
func _over_window() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	if c == null: return false
	for w: Control in [dev_panel, choice_panel]: if w == c or w.is_ancestor_of(c): return true
	return false


## Punkt auf dem Boden unter dieser Bildschirmstelle
func _ground_at(m: Vector2) -> Vector3:
	var from := cam.project_ray_origin(m)
	var ray := cam.project_ray_normal(m)
	return from - ray * (from.y / ray.y)


func hero() -> Heroes.Hero:
	return sim.heroes.list[me]


func _right_click() -> void:
	if tool_name != "":
		set_tool("")
		ober.bau.schliesse()
		return
	var foe := _enemy_at() if hover_pos.x > -900 and not sim.ended() else -1
	_rechts_auf = sim.e_id[foe] if foe >= 0 else 0
	var o := _order()
	if o.has("cmd"): send(o.cmd)
	if o.has("text"): say(o.text, 2)


## Doppelter Rechtsklick: Alle eigenen Tuerme schiessen auf diesen Gegner, sobald er in ihrer Reichweite ist. Er
## laeuft, deshalb zaehlt auch, wen der erste Klick getroffen hat.
func _mark_foe() -> bool:
	if tool_name != "" or sim.ended() or hover_pos.x < -900: return false
	var foe := _enemy_at()
	var id := sim.e_id[foe] if foe >= 0 else _rechts_auf if sim.e_id.has(_rechts_auf) else 0
	if id == 0: return false
	send({"type": "fokus", "gegner": id})
	return true


## Was ein Rechtsklick an dieser Stelle bewirkt. Danach richtet sich auch der Mauszeiger,
## deshalb steht die Entscheidung nur hier. art: laufen, angriff, fern (geht gerade nicht), nichts
func _order() -> Dictionary:
	if hover_pos.x < -900 or sim.ended(): return {"art": "nichts"}
	var h := hero()
	if h.state == Heroes.State.FLYING: return {"art": "nichts"}
	if h.state == Heroes.State.DOCKED or sim.anchored:
		# Im Turm laeuft er nicht, sucht sich auf Befehl aber ein Ziel aus.
		var foe_ := _enemy_at() if h.present() else -1
		if foe_ < 0: return {"art": "nichts"}
		if h.pos.distance_to(Vector2(sim.e_cx[foe_], sim.e_cy[foe_])) > Heroes.attack_range(sim, h): return {"art": "fern"}
		return {"art": "angriff", "cmd": {"type": "held_ziel", "gegner": sim.e_id[foe_], "folgen": false}}
	var walk := {"art": "nichts"} if wasd else {"art": "laufen", "cmd": {"type": "held_gehe", "pos": _target_pos()}}
	if not h.present(): return walk
	var b := _over_building()
	var t := _tunnel_at()
	if not wasd:
		if t >= 0: return {"art": "laufen", "cmd": {"type": "held_gehe", "pos": MazeGrid.TUNNELS[t]}}
		if EnemyBase.is_jammer(b): return walk
	var reach := Heroes.attack_range(sim, h)
	if b >= 0 and not EnemyBase.is_jammer(b):
		if not sim.base.attackable(b): return {"art": "fern", "text": "Die Base ist geschützt, bis die Front an beiden Störsendern vorbei ist"}
		if wasd and sim.base.list[b].distance(h.pos) > reach: return {"art": "fern"}
		return {"art": "angriff", "cmd": {"type": "held_angriff", "ziel": b, "folgen": not wasd}}
	var foe := _enemy_at()
	if foe < 0: return walk
	if wasd and h.pos.distance_to(Vector2(sim.e_cx[foe], sim.e_cy[foe])) > reach: return {"art": "fern"}
	return {"art": "angriff", "cmd": {"type": "held_ziel", "gegner": sim.e_id[foe], "folgen": not wasd}}


## Pfeil = laufen, rotes Fadenkreuz = angreifen, graues = Ziel nicht erreichbar. Mit Bauteil
## oder beim Zielen mit Q und E gibt der Rechtsklick keinen Befehl, dann bleibt es beim Pfeil.
func _update_cursor(delta: float) -> void:
	cursor_wait -= delta
	if cursor_wait > 0.0: return
	cursor_wait = 0.04          # alle Gegner abzusuchen muss nicht in jedem Bild sein
	var kind := "laufen"
	if not menu.visible and tool_name == "" and not aiming:
		var art: String = _order().art
		if art in ["angriff", "fern"]: kind = art
	cursor.show_kind(kind, get_window().size.y)


## Offener Tunnel unter der Maus, -1 = keiner. Etwas groesser als das Loch, damit man es trifft.
func _tunnel_at() -> int:
	for t in MazeGrid.TUNNELS.size():
		if sim.base.tunnel_open(t) and hover_pos.distance_to(MazeGrid.TUNNELS[t]) <= MazeGrid.TUNNEL_R[t] + 0.45: return t
	return -1


## Gegner unter der Maus, -1 = keiner. Grosse Gegner sind leichter zu treffen. Kleine nur knapp, sonst bleibt
## der Held im Gedraenge an jedem haengen, neben den man klickt.
func _enemy_at(extra := 0.0) -> int:
	var best := -1
	var best_d := 1.0
	for i in sim.count:
		var size: float = maxf(0.65, sim.types[sim.e_type[i]].groesse) + extra
		var d := Vector2(sim.e_cx[i], sim.e_cy[i]).distance_to(hover_pos) / size
		if d < best_d and sim.e_hp[i] > 0.0:
			best_d = d
			best = i
	return best


## Bauteil unter dem Mauszeiger. Folgt dem Sichtstrahl von oben nach unten, damit auch
## Klicks auf Oberseite und Vorderseite den Turm treffen und nicht das Feld dahinter.
## marked = auch Vormerkungen
func _pick_part(marked := false) -> Vector2i:
	if hover_pos.x < -900: return Vector2i(-1, -1)
	var m := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(m)
	var ray := cam.project_ray_normal(m)
	var y := 3.6
	while y >= 0.0:
		var p := from - ray * ((from.y - y) / ray.y)
		var c := Vector2i(floori(p.x), floori(p.z))
		# Ein Klick auf den Helden im Turm meint den Turm.
		if sim.parts.has(c) and y <= hoehen[sim.parts[c].kind] + (1.5 if sim.is_dock(c) else 0.0): return c
		if marked and sim.queue.marks.has(c) and y <= hoehen[sim.queue.marks[c].kind]: return c
		y -= 0.05
	return Vector2i(-1, -1)


## Nummer des Gebaeudes unter der Maus, -1 = keins
func _over_building() -> int:
	if hover_pos.x < -900: return -1
	for i in range(16, -1, -1):
		var p := _mouse_at_height(i * 0.25)
		var c := Vector2i(floori(p.x), floori(p.y))
		if not MazeGrid.walkable_shape(c.x, c.y): continue
		var b := sim.base.solid[c.x + c.y * MazeGrid.LANE_LEN]
		if b > 0: return b - 1
	return -1


## Ziel fuer den Helden: auf einem Bauteil zaehlt dessen Oberseite, sonst der Boden.
func _target_pos() -> Vector2:
	var c := _pick_part()
	return hover_pos if c.x < 0 else _mouse_at_height(_part_height(c)).clamp(Vector2(c), Vector2(c) + Vector2(0.99, 0.99))


func _mouse_at_height(y: float) -> Vector2:
	var m := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(m)
	var ray := cam.project_ray_normal(m)
	var p := from - ray * ((from.y - y) / ray.y)
	return Vector2(p.x, p.z)


## Hoehe des Bauteils auf diesem Feld, 0 = Boden. Verkaufte Teile sind flach.
func _part_height(c: Vector2i) -> float:
	if not sim.parts.has(c): return 0.0
	return hoehen[sim.parts[c].kind] * (0.4 if sim.parts[c].leaving >= 0 else 1.0)


## alle = dazu alle anderen eigenen Tuerme derselben Art auf der ganzen Karte
func select(c: Vector2i, alle := false) -> void:
	gruppe.clear()
	if alle and not sim.is_dock(c):
		for o: Vector2i in sim.parts:
			var p: Dictionary = sim.parts[o]
			if o == c or p.kind == sim.parts[c].kind and p.player == me and p.leaving < 0: gruppe.append(o)
	_show_selection(c)


## Nach einem Umbau: Was von der Auswahl noch steht, bleibt ausgewaehlt.
func _keep_selection() -> void:
	gruppe = gruppe.filter(func(c: Vector2i) -> bool: return sim.parts.has(c))
	if not sim.parts.has(selected): _show_selection(gruppe[0] if not gruppe.is_empty() else Vector2i(-1, -1))
	else: _show_selection(selected)


func _show_selection(c: Vector2i) -> void:
	selected = c
	select_box.visible = c.x >= 0
	select_panel.visible = c.x >= 0
	var rest := gruppe.filter(func(o: Vector2i) -> bool: return o != c) if gruppe.size() > 1 else []
	group_boxes.multimesh.instance_count = rest.size()
	for i in rest.size(): group_boxes.multimesh.set_instance_transform(i, _frame_of(rest[i]))
	hover_timer = 0.0
	if c.x < 0: return
	select_box.transform = _frame_of(c)
	_fill_select()


## Rahmen um ein Bauteil. Am Heldenturm steht der Held mit darin.
func _frame_of(c: Vector2i) -> Transform3D:
	var high: float = hoehen[sim.parts[c].kind] + (1.8 if sim.is_dock(c) else 0.1)
	return Transform3D(Basis.from_scale(Vector3(1.08, high, 1.08)), Vector3(c.x + 0.5, high / 2.0 - 0.05, c.y + 0.5))


## Was gerade ausgewaehlt ist: ein Turm oder alle seiner Art
func chosen_parts() -> Array[Vector2i]:
	if gruppe.size() > 1: return gruppe
	var out: Array[Vector2i] = []
	if selected.x >= 0: out.append(selected)
	return out


## Der Kasten zum ausgewaehlten Turm. Auch zwischendurch, wenn Gold dazukommt.
func _fill_select() -> void:
	if selected.x < 0 or not sim.parts.has(selected): return
	var p: Dictionary = sim.parts[selected]
	var k: Dictionary = cfg.bauteile[p.kind]
	var d := {"name": k.name, "bild": UiTeile.bild(p.kind + ".png"), "werte": ober.bau.werte(p.kind, p.player), "weg": p.leaving >= 0, "noetig": sim.is_dock(selected), "zusatz": "",
		"erstattung": p.paid * cfg.spiel.abriss_erstattung, "auf": "", "ziel": Tuerme.ZIELE_HELD.get(p.ziel, ""), "fremd": sim.is_dock(selected) and _dock_owner(selected) != me, "wirkt": k.has("art"), "zahl": gruppe.size() if gruppe.size() > 1 else 1}
	if d.weg: d.zusatz = "Wird abgerissen, sobald das Maze frei ist"
	elif d.noetig: d.zusatz = "Fester Platz von %s" % (_name_of(_dock_owner(selected)) if multi() else "deinem Helden")
	elif multi(): d.zusatz = "von %s" % (_name_of(p.player) if not sim.eco.list[p.player].away else "allen")
	var to := better(p.kind)
	if to != "":
		d.auf = "vorgemerkt" if sim.queue.marks.has(selected) and sim.queue.marks[selected].kind == to else "preis"
		d.auf_name = cfg.bauteile[to].name
		d.preis = sim.swap_cost(selected, to, me)
		d.teuer = sim.eco.list[me].gold < d.preis
	elif next_stage(p.kind) != "":
		d.auf = "schloss"
		d.auf_name = cfg.bauteile[next_stage(p.kind)].name
		d.frei = ober.bau.bereit(k.linie)
		d.kerne = sim.eco.line_cost(sim, me, k.linie, k.stufe + 1)
	if d.zahl > 1: _sum_up(d)
	ober.auswahl.setze(d)


## Alle Tuerme der Auswahl zusammen: was Aufwerten kostet und Abreissen bringt
func _sum_up(d: Dictionary) -> void:
	d.erstattung = 0.0
	var preis := 0.0
	var offen_ := 0
	var ziele := {}
	for c in gruppe:
		var p: Dictionary = sim.parts[c]
		if p.leaving < 0: d.erstattung += p.paid * cfg.spiel.abriss_erstattung
		ziele[p.ziel] = true
		var to := better(p.kind)
		if to == "" or sim.queue.marks.has(c) and sim.queue.marks[c].kind == to: continue
		offen_ += 1
		preis += sim.swap_cost(c, to, me)
		d.auf_name = cfg.bauteile[to].name
	d.zusatz = "Alle deine Türme dieser Art"
	if offen_ > 0:
		d.auf = "preis"
		d.preis = preis
		d.teuer = sim.eco.list[me].gold < preis
	elif d.auf == "preis": d.auf = "vorgemerkt"
	if ziele.size() > 1: d.ziel = "verschieden"


## Naechste Stufe derselben Linie, auch wenn sie noch nicht frei ist. "" = es gibt keine
func next_stage(kind: String) -> String:
	var k: Dictionary = cfg.bauteile[kind]
	for o: String in cfg.bauteile: if k.has("linie") and cfg.bauteile[o].get("linie", "") == k.linie and cfg.bauteile[o].stufe == k.stufe + 1: return o
	return ""


## Hoechstes freigeschaltetes Bauteil derselben Linie ueber diesem, von Stufe 3 aus ein Synergie-Turm. "" = keins
func better(kind: String) -> String:
	var k: Dictionary = cfg.bauteile[kind]
	if not k.has("linie") or k.has("aus"): return ""
	var all := stages(k.linie)
	if not all.is_empty() and cfg.bauteile[all[-1]].stufe > k.stufe: return all[-1]
	for o in sim.eco.list[me].synergien:
		if k.linie in cfg.bauteile[o].aus and k.stufe == Economy.VOLL and Tuerme.is_trap(k) == Tuerme.is_trap(cfg.bauteile[o]): return o
	return ""


## Was ein Platz im Baumenue bauen kann: das Bauteil selbst oder die freigeschalteten Stufen der
## Linie, die beste zuletzt. Leer = noch nichts davon frei
func stages(line: String) -> Array[String]:
	var out: Array[String] = []
	if cfg.bauteile.has(line) and not cfg.upgrades.has(line):
		if sim.eco.unlocked(sim, me, line): out.append(line)
		return out
	for k: String in cfg.bauteile: if group(k) == line and sim.eco.unlocked(sim, me, k): out.append(k)
	out.sort_custom(func(a: String, b: String) -> bool: return cfg.bauteile[a].stufe < cfg.bauteile[b].stufe)
	return out


## Platz im Baumenue, zu dem dieses Bauteil gehoert
func group(kind: String) -> String:
	return kind if kind in GRUND or cfg.bauteile[kind].has("aus") else cfg.bauteile[kind].get("linie", kind)


## Bauteil, das der Knopf dieser Linie gerade baut. Gesperrt: das erste, das es dort gibt.
func line_kind(line: String) -> String:
	var all := stages(line)
	if cfg.bauteile.has(line) and not cfg.upgrades.has(line): return line
	if all.is_empty(): return cfg.upgrades[line].stufen[0].schaltet_frei
	return line_tools[line] if line_tools.get(line, "") in all else all[-1]


func _upgrade_selected() -> void:
	if selected.x < 0 or sim.ended(): return
	var any := false
	# Wofuer das Gold nicht reicht, das kommt in die Bau-Queue.
	for c in chosen_parts():
		var to := better(sim.parts[c].kind)
		if to == "" or sim.parts[c].leaving >= 0 or gruppe.size() > 1 and sim.queue.marks.has(c) and sim.queue.marks[c].kind == to: continue
		any = true
		send({"type": "bauen", "kind": to, "cell": c, "warten": true})
	if not any and better(sim.parts[selected].kind) == "" and next_stage(sim.parts[selected].kind) != "": ober.bau.fuehre(cfg.bauteile[sim.parts[selected].kind].linie)


func _next_target() -> void:
	if selected.x < 0 or sim.ended() or sim.parts[selected].ziel == "": return
	if sim.is_dock(selected) and _dock_owner(selected) != me: return
	var all := (Tuerme.ZIELE_HELD if sim.is_dock(selected) else Tuerme.ZIELE).keys()
	var to: String = all[(all.find(sim.parts[selected].ziel) + 1) % all.size()]
	for c in chosen_parts(): if sim.parts[c].ziel != "": send({"type": "ziel", "cell": c, "ziel": to})


## Wessen Held gehoert in diesen Turm?
func _dock_owner(c: Vector2i) -> int:
	for p in sim.heroes.list.size(): if Sim.dock_cell(p) == c: return p
	return me


func _beam_dir(c: Vector2i) -> int:
	return tool_dir if tool_dir >= 0 else sim.tuerme.best_dir(sim, c, int(sim.tower_range(me, tool_name)), sim.grid.route())


## Die Ecke des Felds, in der die Maus auf dem Boden steht, gibt neuen Lasern die Richtung. In der Mitte bleibt sie.
func _aim_beam(c: Vector2i) -> void:
	if cfg.bauteile.get(tool_name, {}).get("art", "") != "strahl" or not MazeGrid.MAZE.has_point(c): return
	var d := hover_pos - Vector2(c) - Vector2(0.5, 0.5)
	if maxf(absf(d.x), absf(d.y)) < 0.12: return
	var to := (0 if d.x > 0.0 else 1) if absf(d.x) >= absf(d.y) else 2 if d.y > 0.0 else 3
	if aim_seen == Vector3i(c.x, c.y, to): return
	aim_seen = Vector3i(c.x, c.y, to)
	tool_dir = to
	hover_timer = 0.0


## Bauen, was geht. Fehlt nur Gold oder steht gerade ein Gegner dort, wird es vorgemerkt.
func _build_cmd(c: Vector2i) -> Dictionary:
	return {"type": "bauen", "kind": tool_name, "cell": c, "dir": tool_dir, "warten": true}


func _remove_cmd(c: Vector2i) -> Dictionary:
	return {"type": "vormerkung_weg" if sim.queue.marks.has(c) else "abreissen", "cell": c}


func _sell_selected() -> void:
	if not sim.ended(): for c in chosen_parts(): if sim.parts[c].leaving < 0: send({"type": "abreissen", "cell": c})


## Eigener Wunsch von 1- bis 4-fach. Zu mehreren gilt der Durchschnitt.
func set_speed(v: float) -> void:
	send({"type": "tempo", "stufe": clampi(roundi(v), 1, 4)})


## Solange das Menue offen ist, steht die Zeit, im Mehrspieler fuer alle. Verglichen wird mit dem Stand der
## Simulation, damit sie auch dann weiterlaeuft, wenn unterwegs ein Befehl verloren geht.
func _halt(delta: float) -> void:
	halt_wait -= delta
	if sim.ended() or menu.visible == (me in sim.halting): return
	if halt_wait > 0.0 and halt_want == menu.visible: return
	halt_want = menu.visible
	halt_wait = 1.0
	send({"type": "pause", "an": halt_want})


## Klick auf die Kachel Q oder R: zielen, der naechste Linksklick loest aus. Noch ein Klick bricht ab.
func aim_by_click(key := KEY_Q) -> void:
	if sim.ended() or sim.selecting or not hero().ready(): return
	if aiming:
		aiming = false
		return
	if key == KEY_Q and hero().bombs <= 0:
		say("%s lädt noch" % cfg.helden[hero().art].q[0], 2)
		return
	# Um den Supporter herum gibt es nichts zu zielen.
	if key == KEY_Q and hero().art == "supporter":
		send({"type": "held_flaeche", "pos": hero().pos})
		return
	ober.bau.schliesse()
	_stop_drag()
	_start_aim(key, true)


func _start_aim(key: int, click: bool) -> void:
	aiming = true
	aim_key = key
	aim_click = click


func go_berserk() -> void:
	if hero().ready() and hero().rage <= 0.0 and hero().cd_rage <= 0.0: send({"type": "held_berserker"})


## Klick auf R. Ghost, Magier und der Tank im Turm zielen damit erst, alle anderen legen gleich los.
func go_ultimate() -> void:
	if not hero().ready() or hero().ult > 0.0 or hero().cd_ult > 0.0 or sim.ended(): return
	if Heroes.aims_ultimate(hero()): aim_by_click(KEY_R)
	else: send({"type": "held_ultimate", "pos": hero().pos})


## Q oder R losgelassen oder nach dem Klick auf die Kachel ins Feld geklickt
func _throw() -> void:
	if hover_pos.x <= -900 and hero().art != "supporter": return
	if aim_key == KEY_R:
		send({"type": "held_ultimate", "pos": _target_pos()})
		return
	if hero().bombs <= 0: return
	send({"type": "held_flaeche", "pos": _target_pos() if hover_pos.x > -900 else hero().pos})
	if hero().art == "soldat": klang.hoer("wurf", hero().pos)


func _stop_drag() -> void:
	drag_from = Vector2i(-1, -1)
	drag_to = drag_from
	plan = null
	hover_timer = 0.0
	if price_tag: price_tag.hide()


## Linke Maustaste losgelassen: ein Feld oder die ganze Linie bauen. Wofuer das Gold nicht
## reicht, wird vorgemerkt.
func _finish_drag() -> void:
	ober.bau.schliesse()
	if drag_from == drag_to: _use_tool(drag_from)
	elif not sim.ended():
		_draw_plan()
		for c in plan.ok: send(_remove_cmd(c) if tool_name == "abreissen" else _build_cmd(c))
		for c in _line():
			if c in plan.short or c in plan.wait: send({"type": "vormerken", "kind": tool_name, "cell": c, "dir": tool_dir})
	_stop_drag()


## Felder der gezogenen Linie. Umschalt baut direkt, sonst haelt sie ein Feld Abstand zu Mauern.
func _line() -> Array[Vector2i]:
	var key := [drag_from, drag_to, tool_name, Input.is_key_pressed(KEY_SHIFT), sim.parts_version, sim.queue.marks.size()]
	if key != _line_key:
		_line_key = key
		_line_cells = Baulinie.weg(sim, tool_name, drag_from, drag_to, key[3])
	return _line_cells


func _use_tool(c: Vector2i) -> void:
	if tool_name == "" or sim.ended(): return
	if tool_name != "abreissen": send(_build_cmd(c))
	elif sim.queue.marks.has(c): send(_remove_cmd(c))
	elif not sim.parts.has(c): say("Hier steht kein Turm", 1.5)
	elif sim.parts[c].leaving >= 0: say("Wird schon abgerissen, sobald die Gegner im Maze weg sind", 3)
	else: send({"type": "abreissen", "cell": c})


func set_tool(t: String) -> void:
	if cfg.bauteile.has(t) and not sim.eco.unlocked(sim, me, t):
		say("%s zuerst freischalten" % cfg.bauteile[t].name, 4)
		if cfg.upgrades.has(cfg.bauteile[t].linie): ober.bau.fuehre(cfg.bauteile[t].linie)
		t = ""
	if t != tool_name:
		tool_dir = -1
		aim_seen = Vector3i(-1, -1, -1)
	tool_name = t
	_stop_drag()
	if t != "": select(Vector2i(-1, -1))
	hover_timer = 0.0
	raster.visible = cfg.bauteile.has(t)


# --- Zeichnen ----------------------------------------------------------------

## Stoersender, Frontlinie und die Leiste oben.
func _draw_front(delta: float) -> void:
	_draw_buildings(delta)
	for t in tunnels:
		t.visible = sim.base.tunnels
		if t.visible: t.draw(sim, me, grafik, delta)


## Gebaeude des Gegners wachsen beim Bauen aus dem Boden und blitzen bei Treffern auf.
func _draw_buildings(delta: float) -> void:
	for i in buildings.size():
		var b := sim.base.list[i]
		buildings[i].visible = b.stands()
		building_bars[i].visible = b.stands() and not jammer_views.has(i)
		if not b.stands(): continue
		var m := building_mats[i]
		var glow: float = m.get_shader_parameter("puls")
		if b.hp < building_seen[i] and b.state == EnemyBase.READY: glow = 2.0
		building_seen[i] = b.hp
		var calm := 0.25 * sin(Time.get_ticks_msec() / 400.0) if b.state == EnemyBase.READY else -0.8
		m.set_shader_parameter("puls", lerpf(glow, calm, 1.0 - exp(-6.0 * delta)))
		if jammer_views.has(i):
			var left: float = jammer_views[i].show_state(b, cfg.stoersender, grafik, delta)
			buildings[i].visible = left > 0.0
			buildings[i].scale.y = maxf(0.02, left)
		else: buildings[i].scale.y = lerpf(0.15, 1.0, b.built) * (TOWER_SIZE if b.kind == "turm" else 1.0)
		var growing := b.state == EnemyBase.BUILDING
		building_bars[i].zeige(b.built if growing else b.hp, Color("9aa3ad") if growing else Color("f0503c"))


func _tower_name(i: int) -> String:
	return "%s %d" % ["Heilturm" if sim.base.list[i].state == EnemyBase.OURS else "Störsender", 1 if i == 0 else 2]


## Der Laufweg ist nur beim Bauen deutlich, sonst fast unsichtbar.
func _fade_route(delta: float) -> void:
	var m: StandardMaterial3D = route_dots.material_override
	m.albedo_color.a = move_toward(m.albedo_color.a, 0.85 if tool_name != "" else 0.05, delta * 4.0)


func _draw_shots() -> void:
	klang.takt(sim)            # zuerst, denn hier werden die Listen geleert
	var g := grafik
	g.spur.takt(sim)
	g.shots_begin()
	g.shots(sim.units.shots, 0.45, 0.35, g.s.team_glut, 0.04)
	var nah := PackedVector2Array()
	var gespuckt := PackedVector2Array()
	for i in range(0, sim.units.hits.size(), 2):
		var weit := sim.units.hits[i].distance_squared_to(sim.units.hits[i + 1]) > 36.0
		(gespuckt if weit else nah).append_array([sim.units.hits[i], sim.units.hits[i + 1]])
	g.shots(nah, 0.35, 0.4, g.s.feind_glut, 0.04)
	g.shots(gespuckt, 0.6, 0.4, Color("9be81e"), 0.075)
	for i in range(0, mini(gespuckt.size(), 24), 2):
		var p := gespuckt[i + 1]
		g.puff(true, Vector3(p.x, 0.4, p.y), Vector3(0, 1.2, 0), 3.0, 0.35, 0.3, 0.9, Color(0.6, 0.95, 0.15, 0.7))
	g.shots(sim.base.shots, 4.0, 0.8, g.s.saeure, 0.13)
	g.shots(sim.base.own_shots, 3.35, 0.6, g.s.team_glut, 0.13)
	tower_fx.draw(sim)
	hero_fx.draw(sim)
	mortar_view.draw(sim)
	unit_fx.draw(sim)
	mini_view.draw(sim)
	# Jeder Schuss ist eine kurze Salve: in jedem Takt ein Geschoss aus dem Lauf, leicht gestreut.
	for i in range(0, sim.hero_shots.size(), 2):
		salvos.append([sim.hero_shots[i], sim.hero_shots[i + 1], _shooter(sim.hero_shots[i]), SALVO])
	for i in range(salvos.size() - 1, -1, -1):
		var v := salvos[i]
		var to: Vector2 = v[1] + Vector2(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25))
		g.bolts.shoot(hero_views[v[2]].fire(v[1]), Vector3(to.x, 0.4, to.y), 1.6 if sim.heroes.list[v[2]].rage > 0.0 else 1.0)
		v[3] -= 1
		if v[3] <= 0: salvos.remove_at(i)
	g.shots(sim.heroes.hits, 0.5, 1.0, g.s.feind_glut, 0.05)
	g.shots_end()
	for l: PackedVector2Array in [sim.units.shots, sim.units.hits, sim.base.shots, sim.base.own_shots, sim.shots, sim.chains, sim.hero_shots, sim.heroes.hits]: l.clear()
	for p in sim.heroes.blasts: _blast(p)
	sim.heroes.blasts.clear()
	_draw_booms()
	_count_up()


## Granaten der ultimativen Faehigkeit: dickes Geschoss mit Leuchtspur, am Ziel eine kleine Explosion
func _draw_booms() -> void:
	var l := sim.heroes.booms
	for i in range(0, l.size(), 2):
		var from := hero_views[_shooter(l[i])].fire(l[i + 1])
		var to := Vector3(l[i + 1].x, 0.4, l[i + 1].y)
		grafik.bolts.shoot(from, to, 3.2)
		grafik.puff(true, from, Vector3.ZERO, 0.0, 0.14, 1.5, 0.5, Color(1.0, 0.7, 0.3, 0.9))
		tower_fx.granate(l[i + 1], cfg.held.ultimate.radius)
	if not l.is_empty(): boss_view.shake = maxf(boss_view.shake, 0.22)
	l.clear()


## Welcher Held steht an der Stelle, von der geschossen wurde?
func _shooter(at: Vector2) -> int:
	var best := 0
	for p in sim.heroes.list.size():
		if sim.heroes.list[p].pos.distance_squared_to(at) < sim.heroes.list[best].pos.distance_squared_to(at): best = p
	return best


## Sammelt ein, was in diesem Takt verdient und ausgeteilt wurde.
func _count_up() -> void:
	# Mit Alt zaehlt jeder Treffer, auch der von Tuermen und Einheiten, sonst nur, was der Held austeilt.
	var dealt := sim.all_hits if sim.show_hits else sim.heroes.dealt
	for i in range(0, dealt.size(), 4):
		if int(dealt[i + 3]) == me: numbers.add("schaden", Vector2(dealt[i], dealt[i + 1]), dealt[i + 2])
	sim.heroes.dealt.clear()
	sim.all_hits.clear()
	var h := hero()
	if h.present():
		var share := sim.eco.kill_share(sim, me, sim.heroes.alive_count())
		var xp := Heroes.xp_share(sim, h)
		for i in range(0, sim.gains.size(), 4):
			var at := Vector2(sim.gains[i], sim.gains[i + 1])
			numbers.add("gold", at, sim.gains[i + 2] * share)
			numbers.add("xp", at, sim.gains[i + 3] * xp)
	sim.gains.clear()


## Was die eigenen Arbeiter bringen, steigt alle paar Sekunden neben dem Goldstand auf.
func _show_income(delta: float) -> void:
	income_wait -= delta
	var got := sim.eco.list[me].from_workers - income_seen
	if income_wait > 0.0 or got < 1.0: return
	income_wait = 4.0
	income_seen += floorf(got)
	var l := Label.new()
	l.text = "+%s" % UiTeile.kurz(got)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTeile.schrift(true))
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", UiTeile.GOLD)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	hud.add_child(l)
	l.custom_minimum_size.x = 64
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.global_position = ober.team.gold_platz() + Vector2(0, 26)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 30.0, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


func _blast(p: Vector2) -> void:
	grafik.explosion(p, minf(3.5, cfg.held.flaeche.radius * 0.7))


## Wo der Held im Bild steht: auf seinem Turm, im Flug auf einer flachen Bahn, sonst am Boden oder auf Bauteilen
func _hero_at(h: Heroes.Hero) -> Vector3:
	if h.hop > 0.0:
		# Vom Turm ins Maze und zurueck
		var ganz: float = Heroes.val(sim, h, "flaeche").sprung_s
		var s := clampf(1.0 - (h.hop + Sim.DT * (1.0 - alpha)) / ganz, 0.0, 1.0) * 2.0
		var hin := s if s < 1.0 else 2.0 - s
		var wo := h.pos.lerp(h.hop_to, hin)
		return Vector3(wo.x, HeldenBild.TOP * (1.0 - hin) + 3.0 * 4.0 * hin * (1.0 - hin), wo.y)
	if h.art == "nahkaempfer" and h.ult > 0.0:
		var wo := h.blade_prev.lerp(h.blade, alpha)
		return Vector3(wo.x, HeldenBild.TOP if h.blade == h.pos and h.state == Heroes.State.DOCKED else 0.0, wo.y)
	if h.state == Heroes.State.DOCKED: return Vector3(h.pos.x, HeldenBild.TOP, h.pos.y)
	if h.state != Heroes.State.FLYING: return Vector3(h.pos.x, 0.0 if h.state == Heroes.State.DEAD else _part_height(Heroes.cell(h.pos)), h.pos.y)
	var t := clampf(1.0 - (h.timer + Sim.DT * (1.0 - alpha)) / h.fly_s, 0.0, 1.0)
	var p := h.fly_from.lerp(h.fly_to, t)
	var home := h.dock.x >= 0
	var high := clampf(h.fly_from.distance_to(h.fly_to) * 0.15, 5.0, 26.0)
	return Vector3(p.x, lerpf(0.0 if home else HeldenBild.TOP, HeldenBild.TOP if home else 0.0, t) + high * 4.0 * t * (1.0 - t), p.y)


func _draw_heroes(delta: float) -> void:
	for p in hero_views.size():
		var one := sim.heroes.list[p]
		hero_views[p].draw(one, Heroes.max_hp(sim, one), delta, sim.time)
	var h := hero()
	goal_ring.visible = h.goal != Vector2.INF
	if goal_ring.visible: goal_ring.position = Vector3(h.goal.x, _part_height(Heroes.cell(h.goal)) + 0.08, h.goal.y)
	reach_ring.visible = h.ready()
	var at := hero_views[me].position
	reach_ring.position = Vector3(at.x, 0.07, at.z)
	var r := Heroes.attack_range(sim, h)
	reach_ring.scale = Vector3(r, 1, r)


## Gehaltene Faehigkeit: Reichweite um den Helden und Trefferflaeche an der Maus. Dazu der
## Ring unter dem Gegner, den der Held gerade verfolgt.
## Der markierte Gegner: goldener Ring und ein Pfeil darueber, der auf und ab wippt
func _draw_mark() -> void:
	var i := sim.e_id.find(sim.focus[me]) if sim.focus[me] > 0 else -1
	mark_ring.visible = i >= 0 and sim.e_under[i] == 0
	mark_tip.visible = mark_ring.visible
	if not mark_ring.visible: return
	var g := Grafik.shown_size(sim.types[sim.e_type[i]].groesse)
	var at := Vector3(lerpf(sim.e_px[i], sim.e_cx[i], alpha), 0.0, lerpf(sim.e_py[i], sim.e_cy[i], alpha))
	var t := Time.get_ticks_msec() / 1000.0
	var weit := clampf(zoom / 40.0, 1.0, 2.2)
	var r := maxf(1.0, g * 1.35) * (1.0 + 0.08 * sin(t * 7.0)) * sqrt(weit)
	mark_ring.position = at + Vector3(0, 0.14, 0)
	mark_ring.scale = Vector3(r, 1.0, r)
	mark_tip.position = at + Vector3(0, 1.6 + 1.5 * g + (0.6 + 0.25 * sin(t * 7.0)) * weit, 0)
	mark_tip.scale = Vector3.ONE * weit
	mark_tip.rotation.y = t * 2.0


func _draw_aim() -> void:
	var h := hero()
	if not h.ready() or aiming and aim_key == KEY_R and not Heroes.aims_ultimate(h): aiming = false
	var foe := sim.e_id.find(h.foe_id) if h.foe_id > 0 else -1
	foe_ring.visible = foe >= 0
	if foe >= 0:
		var size: float = maxf(0.6, Grafik.shown_size(sim.types[sim.e_type[foe]].groesse) * 1.1) * (1.0 + 0.1 * sin(Time.get_ticks_msec() / 90.0))
		foe_ring.position = Vector3(sim.e_cx[foe], 0.12, sim.e_cy[foe])
		foe_ring.scale = Vector3(size, 1, size)
	_draw_mark()
	aim_ring.visible = aiming
	aim_disc.visible = aiming and hover_pos.x > -900
	if not aiming: return
	var bombe := aim_key == KEY_R
	var r: float = Heroes.ultimate_range(sim, h) if bombe else Heroes.area_range(sim, h)
	# Ohne Zielpunkt reicht der Kreis um ihn: Hieb am Boden und Verstaerken
	var nah: bool = not bombe and (h.art == "supporter" or h.art == "nahkaempfer" and h.state != Heroes.State.DOCKED)
	if nah: r = Heroes.area_radius(sim, h)
	var c := Color("ffb02e") if h.bombs > 0 else Color("8b95a8")
	if bombe: c = Color("ff4030")
	if nah or h.art == "ghost" and not bombe or h.art == "tank": aim_disc.hide()      # Bahn und Wand zeigt hero_fx
	var up := (HeldenBild.TOP if h.state == Heroes.State.DOCKED else _part_height(Heroes.cell(h.pos))) + 0.14
	aim_ring.position = Vector3(h.pos.x, up, h.pos.y)
	aim_ring.scale = Vector3(r, 1, r)
	aim_ring.material_override.albedo_color = Color(c, 0.9)
	if not aim_disc.visible: return
	var at := h.pos + (_target_pos() - h.pos).limit_length(r)
	var size: float = Heroes.val(sim, h, "ultimate").radius if bombe else Heroes.area_radius(sim, h) * (0.85 if h.art == "nahkaempfer" else 1.0)
	aim_disc.position = Vector3(at.x, _part_height(Heroes.cell(at)) + 0.16, at.y)
	aim_disc.scale = Vector3(size, 1, size)
	aim_disc.material_override.albedo_color = Color(c, 0.38)


## Je Spieler eine Figur, im Mehrspieler mit Namen und eigener Farbe
func _build_heroes() -> void:
	for v in hero_views:
		v.forget(grafik)
		v.queue_free()
	hero_views.clear()
	for p in sim.heroes.list.size():
		var st := Stil.hole("industrie")
		if multi():
			st.umhang = Netz.COLORS[p]
			st.gold = Netz.COLORS[p]
		var v := HeldenBild.new()
		add_child(v)
		v.setup(self, grafik, st, netz.names[p] if multi() else "", Netz.COLORS[p], sim.heroes.list[p].art)
		if p == me: v.numbers = numbers
		v.place(sim.heroes.list[p])
		hero_views.append(v)


func _draw_parts() -> void:
	for k: String in part_lists: part_lists[k].clear()
	for c: Vector2i in sim.parts: part_lists[sim.parts[c].kind].append(c)
	for c: Vector2i in grafik.head_angles.keys(): if not sim.parts.has(c): grafik.head_angles.erase(c)
	grafik.head_cells.clear()
	var fest := {}
	for c: Vector2i in sim.parts: if not Tuerme.is_trap(cfg.bauteile[sim.parts[c].kind]): fest[c] = true
	formen.clear()
	var besonders := [[], [], []]
	for c: Vector2i in fest:
		formen[c] = Mauerform.form(fest, c)
		var art: int = formen[c][0]
		if sim.parts[c].kind == "mauer":
			if art != Mauerform.GERADE: besonders[0 if art == Mauerform.ECKE else 1].append(c)
		elif art == Mauerform.ECKE and sim.parts[c].kind != "andockturm": besonders[2].append(c)
	part_lists["mauer"] = part_lists["mauer"].filter(func(c: Vector2i) -> bool: return formen[c][0] == Mauerform.GERADE)
	for i in 3: _fill_parts(knoten[i].multimesh, besonders[i])
	var cold := []
	for k: String in part_views:
		var cells: Array = part_lists[k]
		_fill_parts(part_views[k][0].multimesh, cells)
		if cfg.bauteile[k].has("bremsen"): cold.append_array(cells)
		if part_views[k][1] == null: continue
		_fill_parts(part_views[k][1].multimesh, cells)
		for i in cells.size():
			var c: Vector2i = cells[i]
			var p: Dictionary = sim.parts[c]
			if p.leaving >= 0: continue
			grafik.head_cells[c] = [part_views[k][1], i, k]
			var to := Vector2(MazeGrid.DX[p.dir], MazeGrid.DY[p.dir]) if cfg.bauteile[k].art == "strahl" else Vector2.from_angle(-grafik.head_angles.get(c, 0.0))
			grafik.drehen(c, Vector2(c) + Vector2(0.5, 0.5), Vector2(c) + Vector2(0.5, 0.5) + to, grafik.head_tilt.get(c, 0.0))
	var lagen := [[], [], [], []]
	var stuecke := []
	for c: Vector2i in sim.parts:
		if not fest.has(c): continue
		for n in 4:
			var d := Mauerform.NACHBARN[n]
			if not Mauerform.verbunden(fest, c, d): continue
			var schraeg := 2 if n % 2 == 1 else 0
			stuecke.append([c, d])
			lagen[schraeg + (0 if (c.x + 2 * c.y) % 4 == 0 else 1)].append(Transform3D(Basis(Vector3.UP, -n * PI / 4), Vector3(c.x + 0.5 + d.x * 0.5, 0, c.y + 0.5 + d.y * 0.5)))
	grafik.licht.gassen(sim, cfg)
	grafik.mauerlicht.baue(stuecke)
	for t in 4:
		stege[t].multimesh.instance_count = lagen[t].size()
		for i in lagen[t].size():
			stege[t].multimesh.set_instance_transform(i, lagen[t][i])
			stege[t].multimesh.set_instance_color(i, Color.WHITE)
	frost_fields.multimesh.instance_count = cold.size()
	for i in cold.size():
		var p: Dictionary = sim.parts[cold[i]]
		var r := sim.tower_range(p.player, p.kind) if p.leaving < 0 else 0.01
		frost_fields.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1, r)), Vector3(cold[i].x + 0.5, 0.055 + 0.0005 * (i % 40), cold[i].y + 0.5)))
		var c := Regler.faerbe(Color(0.35, 0.8, 1.0), p.kind)
		c.a = minf(1.0, 0.16 * Regler.t(p.kind, "hell"))
		frost_fields.multimesh.set_instance_color(i, c)
	tower_fx.place(sim)
	_fill_dots(route_dots.multimesh, sim.grid.route())


func _fill_parts(mm: MultiMesh, cells: Array) -> void:
	mm.instance_count = cells.size()
	for i in cells.size():
		var c: Vector2i = cells[i]
		var p: Dictionary = sim.parts[c]
		# Verkaufte Bauteile sind flach und rot, sperren aber noch.
		var f := 0.4 if p.leaving >= 0 else 1.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, formen[c][1] if formen.has(c) else 0.0) * Basis.from_scale(Vector3(1, f, 1)), Vector3(c.x + 0.5, 0, c.y + 0.5)))
		var own := Color.WHITE.lerp(Netz.COLORS[p.player], 0.35) if multi() and not sim.eco.list[p.player].away else Color.WHITE
		mm.set_instance_color(i, Color(1.4, 0.4, 0.4) if p.leaving >= 0 else own)


func _fill_dots(mm: MultiMesh, cells: Array) -> void:
	mm.instance_count = cells.size()
	for i in cells.size():
		# Auf der Kante zum naechsten Feld, so wie die Gegner laufen
		var to: Vector2i = cells[mini(i + 1, cells.size() - 1)]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3((cells[i].x + to.x) / 2.0 + 0.5, 0.06, (cells[i].y + to.y) / 2.0 + 0.5)))


func _draw_preview() -> void:
	var building: bool = cfg.bauteile.has(tool_name) and MazeGrid.MAZE.has_point(hover)
	ghost.visible = building or (tool_name == "abreissen" and (sim.parts.has(hover) or sim.queue.marks.has(hover)))
	raster.point_at(hover)
	ghost_range.visible = false
	beam_show.clear()
	if tool_name == "" and sim.parts.has(selected):
		var k: Dictionary = cfg.bauteile[sim.parts[selected].kind]
		if k.get("art", "") == "strahl": beam_show.draw(sim, [selected] as Array[Vector2i], sim.parts[selected].dir, int(sim.tower_range(sim.parts[selected].player, sim.parts[selected].kind)), {})
		else: _show_range(selected, maxf(sim.tower_range(sim.parts[selected].player, sim.parts[selected].kind), k.flaeche if Tuerme.is_trap(k) else 0.0))
	preview_dots.multimesh.instance_count = 0
	plan_boxes.multimesh.instance_count = 0
	hover_reason = ""
	price_tag.hide()
	if tool_name == "" and sim.queue.marks.has(hover): hover_reason = _mark_text(hover)
	if drag_from.x >= 0 and drag_from != drag_to:
		ghost.hide()
		_draw_plan()
		return
	plan = null
	if ghost.visible: ghost.position = Vector3(hover.x + 0.5, 0.65, hover.y + 0.5)
	if tool_name == "abreissen" and ghost.visible:
		ghost.material_override.albedo_color = Color(1, 0.6, 0.15, 0.6)
		hover_reason = "Klicken löscht die Vormerkung" if sim.queue.marks.has(hover) else Sim.DOCK_RULE if sim.is_dock(hover) else "Klicken zum Abreißen" if sim.parts[hover].leaving < 0 else "Wird abgerissen, sobald die Gegner im Maze weg sind"
	if not building: return
	hover_reason = sim.check_build(hover, tool_name, me)
	var mat: StandardMaterial3D = ghost.material_override
	# Gelb: geht nur jetzt gerade nicht und wird vorgemerkt
	var later := hover_reason != "" and sim.queue.block(sim, hover, tool_name, me) == ""
	mat.albedo_color = Color(0.3, 1, 0.5, 0.5) if hover_reason == "" else Color(LATER, 0.5) if later else Color(1, 0.25, 0.25, 0.5)
	if later: hover_reason += ". Klicken merkt vor"
	var swap := sim.parts.has(hover)
	if swap: ghost.position.y = 1.0
	var k: Dictionary = cfg.bauteile[tool_name]
	var r := sim.tower_range(me, tool_name)
	if k.get("art", "") == "strahl": _show_beam([hover] as Array[Vector2i])
	else: _show_range(hover, k.flaeche if Tuerme.is_trap(k) else r)
	if hover_reason == "" and swap:
		var cost := sim.swap_cost(hover, tool_name, me)
		hover_reason = "%s ersetzen: %s" % [cfg.bauteile[sim.parts[hover].kind].name, "kostet %d Gold" % ceili(cost) if cost >= 0 else "%d Gold zurück" % -cost]
	elif hover_reason == "" and Tuerme.is_trap(k): hover_reason = "Liegt auf dem Boden, sperrt den Weg nicht"
	elif hover_reason == "":
		var pr := sim.grid.route_if_built([hover] as Array[Vector2i])
		var diff := pr.size() - 1 - sim.grid.route_length()
		hover_reason = "Laufweg %+d m" % diff if diff != 0 else "Laufweg gleich lang"
		_fill_dots(preview_dots.multimesh, pr)
	var bought := 0 if sim.attacking() else sim.eco.stock(me, tool_name)
	if bought > 0: hover_reason += "     Schon gekauft, noch %d frei" % bought
	if k.get("art", "") == "strahl" and hover_reason != "": hover_reason += _beam_text()


## Weg des Strahls von diesen Feldern aus, mit allen Umlenkungen an stehenden und geplanten Lasern
func _show_beam(cells: Array[Vector2i]) -> void:
	var dirs := {}
	for c in cells: dirs[c] = _beam_dir(c)
	beam_show.draw(sim, cells, -1, int(sim.tower_range(me, tool_name)), dirs)


func _beam_text() -> String:
	return "     Strahl %d m%s     Richtung: Maus an den Rand des Felds" % [beam_show.length, ", an der stärksten Stelle %d-fach" % beam_show.most if beam_show.most > 1 else ""]


func _mark_text(c: Vector2i) -> String:
	var m: Dictionary = sim.queue.marks[c]
	var t := "Vorgemerkt%s: %s, %d Gold" % [" von " + _name_of(m.player) if multi() else "", cfg.bauteile[m.kind].name, ceili(maxf(0.0, sim.queue.price(sim, c)))]
	return t + (". Würde jetzt den Weg versperren und wird übersprungen" if m.dead else "")


func _show_range(c: Vector2i, r: float) -> void:
	ghost_range.visible = r > 0.0
	ghost_range.position = Vector3(c.x + 0.5, 0.1, c.y + 0.5)
	ghost_range.scale = Vector3(r, 1, r)


## Vorschau der gezogenen Linie: gruen wird gebaut, gelb vorgemerkt, rot geht nicht. Dazu Preis und neuer Laufweg.
func _draw_plan() -> void:
	plan = Baulinie.drawn(sim, me, tool_name, _line())
	var mm := plan_boxes.multimesh
	var later := plan.short + plan.wait
	var all := plan.ok + later + plan.blocked
	mm.instance_count = all.size()
	for i in all.size():
		var high := _part_height(all[i])
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, maxf(1.0, high / 1.2), 1)), Vector3(all[i].x + 0.5, maxf(0.65, high / 2.0 + 0.06), all[i].y + 0.5)))
		var good := i < plan.ok.size()
		mm.set_instance_color(i, Color(1.0, 0.6, 0.15, 0.55) if good and tool_name == "abreissen" else Color(0.3, 1.0, 0.45, 0.5) if good else Color(LATER, 0.5) if i < plan.ok.size() + later.size() else Color(1.0, 0.2, 0.18, 0.6))
	if tool_name == "abreissen":
		if not plan.ok.is_empty(): price_tag.tell("%d abreißen" % plan.ok.size(), plan.cost, "bekommt zurück, wer bezahlt hat" if multi() else "bekommst du zurück", false)
		elif plan.reason != "": price_tag.tell(plan.reason, -1.0, "", true)
		return
	if cfg.bauteile[tool_name].get("art", "") == "strahl" and plan.size() > 0: _show_beam(plan.ok + later)
	var n := plan.size()
	if n == 0:
		if plan.reason != "": price_tag.tell(plan.reason, -1.0, "", true)
		return
	var head := "%d %s" % [n, cfg.bauteile[tool_name].name if n == 1 else cfg.bauteile[tool_name].mehrzahl]
	if not later.is_empty(): price_tag.tell(head, plan.cost, "%d sofort, %d vorgemerkt" % [plan.ok.size(), later.size()], false)
	elif not plan.blocked.is_empty(): price_tag.tell(head, plan.cost, "%d rote Felder gehen nicht: %s" % [plan.blocked.size(), plan.reason], true)
	elif plan.route.is_empty(): price_tag.tell(head, plan.cost, "", false)
	else: price_tag.tell(head, plan.cost, "Laufweg %+d m" % (plan.route.size() - 1 - sim.grid.route_length()), false)
	if beam_show.most > 1: price_tag.add("Strahl bis %d-fach" % beam_show.most)
	if plan.stock > 0: price_tag.add("%d davon schon gekauft" % plan.stock)
	_fill_dots(preview_dots.multimesh, plan.route)


func _material(c: Color, emission := 0.0, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if emission > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _multi(mesh: Mesh, mat: Material, colors := false, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.custom_aabb = AABB(Vector3(-10, -5, -10), Vector3(270, 20, 130))
	add_child(n)
	return n


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	add_child(n)
	return n


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


## Hoehen fuer Mausklicks, Rahmen und alles, was obenauf steht
func _hoehen() -> void:
	for k: String in part_views:
		hoehen[k] = cfg.bauteile[k].hoehe
		if k == "andockturm": hoehen[k] = HeldenBild.TOP
		if Tuerme.is_trap(cfg.bauteile[k]) or k == "andockturm": continue
		hoehen[k] = 0.99 * Modelle.mauer_faktor() if k == "mauer" else TurmModelle.LAUF[k][0] if part_views[k][1] else part_views[k][0].multimesh.mesh.get_aabb().end.y


func _build_world() -> void:
	grafik = Grafik.new()
	add_child(grafik)
	grafik.setup(Stil.hole("industrie"), cfg.gegner, cfg.einheiten)
	cam = Camera3D.new()
	cam.fov = 45
	cam.far = 600
	add_child(cam)

	var disc := CylinderMesh.new()
	disc.top_radius = 0.5; disc.bottom_radius = 0.5; disc.height = 0.08
	_mesh(disc, _material(Color("ffd75e"), 0.6)).position = Vector3(MazeGrid.WP.x + 0.5, 0.05, MazeGrid.WP.y + 0.5)

	grafik._umgebung = true
	_build_buildings()
	grafik._umgebung = false
	var st := grafik.s
	var part_mat := grafik.material(st.rand_farbe_team)
	for k: String in cfg.bauteile:
		var head := TurmModelle.kopf(k, cfg.bauteile[k], st)
		part_views[k] = [grafik.multi(TurmModelle.koerper(k, cfg.bauteile[k], st), part_mat, true), grafik.multi(head, part_mat, true) if head else null]
		part_lists[k] = []
	for mehr: float in [0.0, 0.4]:
		for tuer: bool in [true, false]: stege.append(grafik.multi(Modelle.steg(st, tuer, mehr), part_mat, true))
	for m: ArrayMesh in [Modelle.eckpfeiler(st), Modelle.endpfeiler(st), Modelle.eckkranz(st)]: knoten.append(grafik.multi(m, part_mat, true))
	_hoehen()
	var field := PlaneMesh.new()
	field.size = Vector2(2, 2)
	var kaelte := _material(Color.WHITE, 0, true)
	# Zum Rand hin weich aus, ganz aussen ist die Reichweite zu Ende
	var verlauf := Gradient.new()
	verlauf.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	verlauf.offsets = PackedFloat32Array([0.0, 0.5, 0.7, 0.88, 1.0])
	verlauf.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	var scheibe := GradientTexture2D.new()
	scheibe.gradient = verlauf
	scheibe.width = 256; scheibe.height = 256
	scheibe.fill = GradientTexture2D.FILL_RADIAL
	scheibe.fill_from = Vector2(0.5, 0.5); scheibe.fill_to = Vector2(1.0, 0.5)
	kaelte.albedo_texture = scheibe
	kaelte.vertex_color_use_as_albedo = true
	frost_fields = _multi(field, kaelte, true)
	raster = Bauraster.new()
	add_child(raster)
	mark_view = Vormerkbild.new()
	add_child(mark_view)
	mark_view.setup(grafik, cfg.bauteile)
	tower_fx = TurmBild.new()
	add_child(tower_fx)
	tower_fx.setup(grafik)
	hero_fx = HeldEffekte.new()
	add_child(hero_fx)
	hero_fx.setup(self, grafik, tower_fx)
	unit_fx = EinheitenBild.new()
	add_child(unit_fx)
	unit_fx.setup(grafik, tower_fx)
	beam_show = StrahlVorschau.new()
	add_child(beam_show)
	for i in MazeGrid.TUNNELS.size():
		var tb := TunnelBild.new()
		add_child(tb)
		tb.setup(self, grafik, i)
		tunnels.append(tb)
	route_dots = _multi(_box(0.22, 0.04, 0.22), _material(Color("ffd75e"), 0.0, true))
	preview_dots = _multi(_box(0.34, 0.06, 0.34), _material(Color("5effa0"), 0.6))
	numbers = Zahlen.new()
	numbers.font = UiTeile.schrift(true)
	add_child(numbers)
	alt_view = AltAnsicht.new()
	add_child(alt_view)
	alt_view.setup()
	boss_view = BossBild.new()
	add_child(boss_view)
	boss_view.setup(grafik)
	fog = NebelBild.new()
	add_child(fog)
	mini_view = MiniBild.new()
	add_child(mini_view)
	mini_view.setup(grafik, self)
	mortar_view = MoerserBild.new()
	add_child(mortar_view)
	mortar_view.setup(grafik, tower_fx)
	var plan_mat := _material(Color.WHITE, 0, true)
	plan_mat.vertex_color_use_as_albedo = true
	plan_boxes = _multi(_box(0.84, 1.2, 0.84), plan_mat, true)
	select_box = _mesh(_box(1, 1, 1), _material(Color(1, 1, 1, 0.45), 0, true))
	group_boxes = _multi(_box(1, 1, 1), _material(Color(1, 1, 1, 0.3), 0, true))
	ghost = _mesh(_box(1, 1.3, 1), _material(Color.GREEN, 0, true))
	var circ := CylinderMesh.new()
	circ.top_radius = 1; circ.bottom_radius = 1; circ.height = 0.02
	ghost_range = _mesh(circ, _material(Color(0.4, 0.7, 1, 0.13), 0, true))
	var tor := TorusMesh.new()
	tor.inner_radius = 0.94; tor.outer_radius = 1.0
	ring = _mesh(tor, _material(Color.CYAN, 0, true))
	var gt := TorusMesh.new()
	gt.inner_radius = 0.35; gt.outer_radius = 0.5
	goal_ring = _mesh(gt, _material(Color(0.5, 1, 0.6, 0.8), 0, true))
	var rt := TorusMesh.new()
	rt.inner_radius = 0.985; rt.outer_radius = 1.0; rt.rings = 96
	reach_ring = _mesh(rt, _material(Color(1, 0.95, 0.7, 0.35), 0, true))
	aim_ring = _mesh(rt, _material(Color.WHITE, 0, true))
	aim_disc = _mesh(circ, _material(Color.WHITE, 0, true))
	foe_ring = _mesh(tor, _material(Color(1, 0.25, 0.2, 0.95), 0, true))
	var gold := _material(Color(1.0, 0.78, 0.15, 0.95), 0, true)
	gold.no_depth_test = true
	mark_ring = _mesh(tor, gold)
	var spitze := CylinderMesh.new()
	spitze.top_radius = 0.55; spitze.bottom_radius = 0.0; spitze.height = 0.95; spitze.radial_segments = 4
	mark_tip = _mesh(spitze, gold)
	for n: MeshInstance3D in [ring, aim_ring, aim_disc, foe_ring, mark_ring, mark_tip]: n.hide()


## Ein Modell je Gebaeudeart, jedes mit eigenem Material zum Aufblitzen
func _build_buildings() -> void:
	var glow := {"stoersender": Color("b25cff"), "spawner": Color("ff4f6d"), "turm": Color("ff9a3d"), "moerser": Color("c8ff3d")}
	var shapes := {}
	for k: String in glow: shapes[k] = Modelle.gebaeude(k, grafik.s)
	for b in EnemyBase.new().list:
		var mat := grafik.material(grafik.s.rand_farbe_feind, 1.6)
		mat.set_shader_parameter("puls", 0.0)
		var node := _mesh(shapes[b.kind], mat)
		node.position = Vector3(b.mid.x, 0, b.mid.y)
		if b.kind == "turm": node.scale = Vector3.ONE * TOWER_SIZE
		var bar := Lebensbalken.new()
		add_child(bar)
		bar.setup(self, 3.6)
		bar.position = node.position + Vector3(0, 5.4 if b.kind != "turm" else 6.0, 0)
		# Lichtschein haengt am Gebaeude und verschwindet mit ihm
		var shine := grafik.pool(b.mid, 5.5 if b.kind != "turm" else 4.5, grafik.s.psi if b.kind == "stoersender" else grafik.s.saeure, 0.4)
		shine.reparent(node)
		buildings.append(node)
		building_mats.append(mat)
		building_bars.append(bar)
		building_seen.append(1.0)
	for i: int in [0, EnemyBase.SECOND]:
		var tower := Heilturm.new()
		add_child(tower)
		tower.setup(grafik, Vector2(buildings[i].position.x, buildings[i].position.z), _material(Color.WHITE, 0, true))
		jammer_views[i] = tower


func _label(t: String, at: Vector3, c: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UiTeile.schrift(true)
	l.font_size = size
	l.pixel_size = 0.02
	l.modulate = c
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at
	add_child(l)
	return l


# --- Oberflaeche -------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	ui_root = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Oberflaeche.thema()
	layer.add_child(root)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	root = hud

	ober = Oberflaeche.new()
	root.add_child(ober)
	ober.setup(self)
	ui_msg = ober.meldung
	select_panel = ober.auswahl

	ui_pause = _text(root, 44, Color("ffe08a"))
	ui_pause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	ui_pause.offset_top = 120

	dev_panel = PanelContainer.new()
	dev_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	dev_panel.offset_left = -400
	dev_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dev_panel.offset_top = 14
	dev_panel.offset_right = -14
	dev_panel.offset_bottom = -130
	dev_panel.hide()
	root.add_child(dev_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dev_panel.add_child(scroll)
	dev_box = VBoxContainer.new()
	dev_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(dev_box)
	_fill_dev()

	over_panel = PanelContainer.new()
	over_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	over_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	over_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(over_panel)
	var margin := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + s, 32)
	over_panel.add_child(margin)
	var ob := VBoxContainer.new()
	ob.add_theme_constant_override("separation", 20)
	margin.add_child(ob)
	over_text = _text(ob, 22)
	over_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_button = _button(ob, "Neu starten (F5)", restart)
	_build_choice(root)
	wahl = Heldenwahl.new()
	ui_root.add_child(wahl)
	wahl.setup(self)
	set_tool("")


# --- Rollen, Karten, Wirtschaft ----------------------------------------------

func _build_choice(root: Control) -> void:
	choice_panel = PanelContainer.new()
	choice_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	choice_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	choice_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	choice_panel.hide()
	root.add_child(choice_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	choice_panel.add_child(v)
	choice_title = _text(v, 24)
	choice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice_box = HBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 14)
	v.add_child(choice_box)


## Zeigt eine Auswahl. Jeder Eintrag: [Name, kleine Zeile, Text, Farbe, Funktion]
func _show_choice(entries: Array) -> void:
	set_tool("")
	ober.bau.schliesse()
	for c in choice_box.get_children(): c.queue_free()
	choices.clear()
	for e: Array in entries:
		var b := _button(choice_box, "", e[4])
		b.custom_minimum_size = Vector2(230, 210)
		var st := _style(Color(e[3]).darkened(0.72))
		st.border_color = Color(e[3])
		st.border_width_top = 5
		b.add_theme_stylebox_override("normal", st)
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(v)
		choices.append(e[4])
		_text(v, 21, Color(e[3]).lightened(0.35)).text = "%d  %s" % [choices.size(), e[0]]
		for l: Array in [[e[1], 14, Color("b8c2d6")], [e[2], 17, Color.WHITE]]:
			var t := _text(v, l[1], l[2])
			t.text = l[0]
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice_panel.show()


func _close_choice() -> void:
	choices.clear()
	choice_panel.hide()


func _offer_roles() -> void:
	choice_title.text = "Wähle deine Rolle"
	var out := []
	for k: String in cfg.rollen:
		var r: Dictionary = cfg.rollen[k]
		out.append([r.name, r.aufgabe, _filled(r.text, r.wert), r.farbe, _choose.bind({"type": "rolle", "rolle": k})])
	_show_choice(out)


func _offer_cards(offer: Array) -> void:
	var out := []
	for k: String in offer:
		var c: Dictionary = cfg.karten[k]
		var r: Dictionary = cfg.rollen[c.rolle]
		var have := sim.eco.list[me].cards.count(k)
		out.append([c.name, r.name + ("   (hast du schon, wirkt zusätzlich)" if have > 0 else ""), _filled(c.text, c.wert * cfg.auswahl.staerke), r.farbe, _choose.bind({"type": "karte", "karte": k})])
	_show_choice(out)


## Setzt den Wert in Prozent ein, falls der Text einen Platz dafuer hat.
func _filled(text: String, value: float) -> String:
	return text % roundi(value * 100) if "%d" in text else text


func _choose(cmd: Dictionary) -> void:
	send(cmd)


func _buy_worker() -> void:
	if not sim.ended(): send({"type": "arbeiter"})


func _bank() -> void:
	if not sim.ended(): send({"type": "tilgen" if sim.eco.list[me].debt > 0 else "kredit"})


func _fill_dev() -> void:
	for c in dev_box.get_children(): c.queue_free()
	_text(dev_box, 18).text = "Entwickleroptionen"
	sliders.clear()
	if is_client: _text(dev_box, 14, Color("b8c2d6")).text = "Die übrigen Werte stellt der Host ein."
	for s: Array in GameConfig.SLIDERS:
		if is_client and not s[0].begins_with("ansicht."): continue
		if s[0].begins_with("wirtschaft.arbeiter") and cfg.schalter.arbeiter <= 0: continue
		if multi() and s[0] == "spiel.spieler": continue
		var l := _text(dev_box, 14, Color("b8c2d6"))
		var v := GameConfig.get_value(cfg, s[0])
		l.text = "%s: %s" % [s[1], _num(v)]
		var sl := HSlider.new()
		sl.min_value = s[2]; sl.max_value = s[3]; sl.step = s[4]
		sl.value = v
		sl.focus_mode = Control.FOCUS_NONE
		sl.scrollable = false       # das Mausrad blaettert nur, sonst verstellt es Werte
		sl.custom_minimum_size.y = 20
		sl.value_changed.connect(func(nv: float) -> void:
			_set_value(s[0], nv)
			l.text = "%s: %s" % [s[1], _num(nv)])
		sl.drag_ended.connect(func(_c: bool) -> void:
			sim.event.emit("wert_geaendert", {"wert": s[0], "neu": sl.value}))
		dev_box.add_child(sl)
		sliders[s[0]] = sl
	_button(dev_box, "Protokoll-Ordner öffnen", func() -> void:
		OS.shell_open(ProjectSettings.globalize_path(GameLog.DIR)))
	if is_client: return
	for n: int in [100, 500, 2000]:
		_button(dev_box, "+ %d Gegner sofort" % n, func() -> void: send({"type": "gegner", "anzahl": n}))
	for k in MiniBosse.pool(sim):
		_button(dev_box, "Mini-Boss: %s" % cfg.gegner[k].name, func() -> void: send({"type": "minibosse", "art": k}))
	_button(dev_box, "+ 50 eigene Einheiten, alle Arten", func() -> void: send({"type": "einheiten", "anzahl": 50, "alle": true}))
	_button(dev_box, "Beide Störsender einnehmen / zurückgeben", func() -> void: send({"type": "stoersender", "an": sim.base.open()}))
	_button(dev_box, "Angriffsphase für alle an / aus", func() -> void: send({"type": "produktion", "an": not sim.producing}))
	_button(dev_box, "Aufbau überspringen: Base fertig, alle Gegnerarten", func() -> void: send({"type": "aufbau"}))
	_button(dev_box, "Base zerstören, Boss kommt", func() -> void: send({"type": "base_weg"}))
	_button(dev_box, "Akt beenden", func() -> void: send({"type": "akt"}))
	_button(dev_box, "+ 1 Level für den Helden", func() -> void: send({"type": "held_level"}))
	_button(dev_box, "+ 10 Kerne", func() -> void: send({"type": "kerne", "menge": 10}))
	_button(dev_box, "+ 1000 Gold", func() -> void: send({"type": "gold", "menge": 1000}))
	_button(dev_box, "Werte speichern", func() -> void:
		var out := cfg.duplicate(true)
		if multi(): out.spiel.spieler = own_cfg.spiel.spieler
		GameConfig.save_user(out)
		say("Gespeichert. Die Werte gelten auch beim nächsten Start."))
	_button(dev_box, "Startwerte wiederherstellen", func() -> void:
		var d := GameConfig.load_defaults()
		for s: Array in GameConfig.SLIDERS:
			if s[0] != "spiel.spieler" or not multi(): _set_value(s[0], GameConfig.get_value(d, s[0]))
		GameConfig.save_user(d)
		_fill_dev.call_deferred())


## Werte der Simulation gelten im Mehrspieler fuer alle, deshalb gehen sie ueber den Host.
func _set_value(path: String, v: float) -> void:
	if multi() and not path.begins_with("ansicht."): send({"type": "wert", "pfad": path, "wert": v})
	else: GameConfig.set_value(cfg, path, v)


# --- Mitspieler --------------------------------------------------------------

func _build_team() -> void:
	team_rows.clear()
	for p in sim.heroes.list.size(): team_rows.append({"asked": 0.0})
	ober.neue_runde()


func _name_heroes() -> void:
	for p in hero_views.size(): hero_views[p].rename(_name_of(p))


## Taste T: Gegner, Bauteil, Gebaeude oder Stelle unter der Maus fuer alle 5 s markieren
func _send_mark() -> void:
	if hover_pos.x < -900 or sim.ended(): return
	var out := {"type": "markieren", "pos": hover_pos, "gegner": 0, "text": ""}
	var c := _pick_part()
	var b := _over_building()
	if c.x >= 0:
		out.pos = Vector2(c) + Vector2(0.5, 0.5)
		out.text = cfg.bauteile[sim.parts[c].kind].name
	elif b >= 0:
		out.pos = sim.base.list[b].mid
		out.text = _tower_name(b) if EnemyBase.is_jammer(b) else BUILDING_NAMES[sim.base.list[b].kind]
	else:
		var i := _enemy_at(1.0)
		if i >= 0:
			out.gegner = sim.e_id[i]
			out.text = sim.types[sim.e_type[i]].name
	send(out)


func _mark(who: int, data: Dictionary) -> void:
	# Jeder hat hoechstens eine Markierung.
	for i in range(marks.size() - 1, -1, -1): if marks[i].who == who: _drop_mark(i)
	var color := Netz.COLORS[who] if multi() else Color("ffe08a")
	var node := Node3D.new()
	add_child(node)
	var circle := _mesh(ring.mesh, _material(color, 0, true))
	circle.reparent(node)
	circle.scale = Vector3(1.4, 1, 1.4)
	var what: String = data.text
	if multi(): what = _name_of(who) + (": " + what if what != "" else "")
	var l := _label(what if what != "" else "Hier", Vector3(0, 4.2, 0), color, 56)
	l.reparent(node)
	l.no_depth_test = true
	node.position = Vector3(data.pos.x, 0.1, data.pos.y)
	marks.append({"who": who, "left": 5.0, "foe": data.gegner})
	mark_nodes.append(node)


func _drop_mark(i: int) -> void:
	mark_nodes[i].queue_free()
	mark_nodes.remove_at(i)
	marks.remove_at(i)


func _draw_marks(delta: float) -> void:
	for i in range(marks.size() - 1, -1, -1):
		var m := marks[i]
		m.left -= delta
		var k := sim.e_id.find(m.foe) if m.foe > 0 else -1
		if m.left <= 0.0 or m.foe > 0 and k < 0:
			_drop_mark(i)
			continue
		if k >= 0: mark_nodes[i].position = Vector3(sim.e_cx[k], 0.1, sim.e_cy[k])
		var pulse := 1.0 + 0.15 * sin(m.left * 8.0)
		mark_nodes[i].get_child(0).scale = Vector3(1.4 * pulse, 1, 1.4 * pulse)


func _update_ui(delta: float) -> void:
	var missing := PackedStringArray()
	if multi() and sim.eco.roles: for p in sim.eco.list.size(): if sim.eco.list[p].role == "" and not sim.eco.list[p].away: missing.append(_name_of(p))
	wahl.aktualisieren()
	hud.visible = not sim.selecting
	ui_pause.visible = not sim.ended() and not choice_panel.visible and not menu.visible and (sim.paused or not missing.is_empty())
	ui_pause.text = "Warte auf %s" % ", ".join(missing) if not missing.is_empty() else "PAUSE\n%s im Menü" % ", ".join(sim.halting.map(_name_of))
	if sim.stage == Sim.Stage.CARDS and choice_panel.visible: choice_title.text = "Akt %d geschafft! Wähle eine Karte   (%d s)" % [sim.act, ceili(sim.stage_left)]
	msg_left -= delta
	if msg_left <= 0: ui_msg.text = hover_reason
	ober.aktualisieren(delta)


func open_menu() -> void:
	menu.show_ingame(not is_client, multi())


func _bar(parent: Node, c: Color, h: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = h
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("151a24")
	var fg := StyleBoxFlat.new()
	fg.bg_color = c
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	parent.add_child(b)
	return b


func _style(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(6)
	b.set_content_margin_all(10)
	return b


func _text(parent: Node, size: int, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Node, t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	parent.add_child(b)
	return b


func _clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01)).replace(".", ",")
