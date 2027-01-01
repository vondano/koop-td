class_name Economy
extends RefCounted
## Konten, Arbeiter, Bank, Rollen und Karten. Jeder Spieler hat sein eigenes Konto.
## Kleine Teams bekommen denselben Topf: Kosten und Ertrag wachsen mit 6 / Spielerzahl.
## Rollen und Karten sind nur Eintraege in der Konfiguration: eine Wirkung und ein Wert.

class Account extends RefCounted:
	var gold := 0.0
	var away := false               # Spieler hat das Spiel verlassen
	var bought := 0                 # gekaufte Arbeiter, bestimmen den naechsten Preis
	var debt := 0.0
	var role := ""
	var cards: Array[String] = []
	var offer: Array[String] = []   # Karten zur Auswahl, leer = nichts zu waehlen
	var kerne := 0                  # zweite Waehrung, nur fuer Upgrades
	var levels := {}                # Linie -> gekaufte Stufen aus cfg.upgrades, in der Reihenfolge der Wahl
	var synergien: Array[String] = []   # freigeschaltete Synergie-Tuerme
	var held := 0                   # Stufen aus cfg.held_stufen, kommen von selbst
	var boni := {}                  # Summe der Wirkungen aus den Held-Stufen
	var vote := false               # bereit fuer die Angriffsphase dieses Akts
	var stock := {}                 # Bauteil -> gekauft, aber noch nicht gesetzt, siehe kaufen
	var orders: Array = []          # bestellte Einheiten, fuer die das Gold noch fehlt: [Nummer der Bestellung, Bauteil]
	var stock_wait := {}            # Bauteil -> Zeit bis zu seiner naechsten Einheit
	var from_kills := 0.0           # Einnahmen, fuers Protokoll
	var from_workers := 0.0

var list: Array[Account] = []
var roles := true                   # Schalter "rollen": aus = niemand waehlt eine Rolle
var team := 1                       # Spielerzahl, nach der sich Kosten und Ertrag richten


func setup(cfg: Dictionary, players: int) -> void:
	team = players
	roles = cfg.schalter.get("rollen", 1) > 0
	for i in players:
		var a := Account.new()
		a.gold = float(cfg.spiel.startgold) / players
		a.kerne = int(cfg.kerne.start)
		list.append(a)


func active() -> int:
	var n := 0
	for a in list: if not a.away: n += 1
	return n


## Alle, die noch mitspielen, haben eine Rolle.
func ready() -> bool:
	if not roles: return true
	for a in list: if not a.away and a.role == "": return false
	return true


## Gold unter allen aufteilen, die noch mitspielen
func share(amount: float) -> void:
	for a in list: if not a.away: a.gold += amount / active()


## 6 / Spielerzahl
func scale() -> float:
	return 6.0 / team


## Summe einer Wirkung aus Rolle, Karten und Upgrades
func effect(sim: Sim, p: int, what: String) -> float:
	var a := list[p]
	var sum: float = a.boni.get(what, 0.0)
	if a.role != "" and sim.cfg.rollen[a.role].wirkung == what: sum += sim.cfg.rollen[a.role].wert
	for c in a.cards:
		if sim.cfg.karten[c].wirkung == what: sum += sim.cfg.karten[c].wert * sim.cfg.auswahl.staerke
	return sum


func price(sim: Sim, p: int, kind: String) -> float:
	var off := effect(sim, p, "bau_rabatt")
	if kind == "mauer": off += effect(sim, p, "mauer_rabatt")
	return maxf(0.0, roundf(sim.cfg.bauteile[kind].kosten * (1.0 - off)))


# --- Einheiten kaufen --------------------------------------------------------
# In der Angriffsphase kauft man einen Turm, ohne ihn zu setzen (stock). Bis er steht, kommt seine Einheit
# mit jedem Schub. In der naechsten Verteidigung setzt der Kaeufer ihn, ohne noch einmal zu bezahlen.

const MOST_ORDERS := 99

func stock(p: int, kind: String) -> int:
	return list[p].stock.get(kind, 0)


## Schon bezahlte Tuerme, die noch nicht stehen
func stock_left(p: int) -> int:
	var n := 0
	for k: String in list[p].stock: n += list[p].stock[k]
	return n


## Was dieses Bauteil jetzt beim Setzen kostet
func due(sim: Sim, p: int, kind: String) -> float:
	return 0.0 if stock(p, kind) > 0 and not sim.attacking() else price(sim, p, kind)


func take_stock(sim: Sim, p: int, kind: String) -> void:
	if stock(p, kind) > 0 and not sim.attacking(): list[p].stock[kind] -= 1


## So viele dieser Einheit sind bestellt und noch nicht bezahlt
func ordered(p: int, kind: String) -> int:
	var n := 0
	for o: Array in list[p].orders: if o[1] == kind: n += 1
	return n


## Bezahlt eine Einheit, wenn das Gold reicht.
func buy(sim: Sim, p: int, kind: String) -> bool:
	var a := list[p]
	var sum := price(sim, p, kind)
	if a.gold < sum: return false
	a.gold -= sum
	a.stock[kind] = stock(p, kind) + 1
	sim.event.emit("gekauft", {"spieler": p, "teil": kind, "zahl": a.stock[kind]})
	return true


## Der Spieler geht: Was er gekauft und nicht gesetzt hat, wird wieder Gold.
func sell_stock(sim: Sim, p: int) -> float:
	var sum := 0.0
	for k: String in list[p].stock: sum += list[p].stock[k] * price(sim, p, k)
	list[p].stock.clear()
	list[p].orders.clear()
	list[p].stock_wait.clear()
	return sum


# --- Upgrades ----------------------------------------------------------------
# Upgrades kosten nur Kerne, jeder Spieler hat seine eigenen. Die Reihenfolge steht fest:
#   erste Linie bis Stufe 3, zweite Linie bis Stufe 3, Synergie-Turm aus beiden,
#   dritte Linie bis Stufe 3, zweiter Synergie-Turm aus der dritten und einer der ersten beiden.
# Der Spieler waehlt nur, welche Linie. Eine Stufe schaltet ein Bauteil frei, bezahlt werden die Tuerme extra.

const LINIEN := 3               # so viele Linien gibt es je Spieler
const VOLL := 3                 # letzte Stufe einer Linie

func level(p: int, line: String) -> int:
	return list[p].levels.get(line, 0)


func unlocked(sim: Sim, p: int, kind: String) -> bool:
	var k: Dictionary = sim.cfg.bauteile[kind]
	if k.has("aus"): return kind in list[p].synergien
	return not k.has("linie") or level(p, k.linie) >= k.stufe


## Synergie-Turm aus diesen zwei Linien, die Reihenfolge ist egal
static func pair(cfg: Dictionary, a: String, b: String) -> String:
	for k: String in cfg.bauteile:
		if cfg.bauteile[k].has("aus") and a in cfg.bauteile[k].aus and b in cfg.bauteile[k].aus: return k
	return ""


## Was als Naechstes dran ist: Linien zur Wahl, die laufende Linie oder Synergie-Tuerme. Leer = alles gekauft
func options(sim: Sim, p: int) -> Array[String]:
	var out: Array[String] = []
	var a := list[p]
	var mine: Array = a.levels.keys()
	for l: String in mine:
		if a.levels[l] < VOLL:
			out.append(l)
			return out
	if mine.size() >= 2 and a.synergien.is_empty(): out.append(pair(sim.cfg, mine[0], mine[1]))
	elif mine.size() >= LINIEN:
		if a.synergien.size() == 1: for i in 2: out.append(pair(sim.cfg, mine[i], mine[2]))
	else: for l: String in sim.cfg.upgrades: if not l in mine: out.append(l)
	return out


## Steht gerade die Wahl einer neuen Linie an?
func picks_line(sim: Sim, p: int) -> bool:
	var o := options(sim, p)
	return not o.is_empty() and sim.cfg.upgrades.has(o[0]) and level(p, o[0]) == 0


## Kerne fuer Stufe nr einer Linie. Je spaeter eine Linie gewaehlt wird, desto teurer ist sie.
func line_cost(sim: Sim, p: int, line: String, nr: int) -> int:
	var at: int = list[p].levels.keys().find(line)
	if at < 0: at = list[p].levels.size()
	return int(sim.cfg.kerne["linie_%d" % (mini(at, LINIEN - 1) + 1)]["stufe_%d" % clampi(nr, 1, VOLL)])


## Kerne fuer das naechste Upgrade: Linie oder Synergie-Turm
func cost(sim: Sim, p: int, what: String) -> int:
	return line_cost(sim, p, what, level(p, what) + 1) if sim.cfg.upgrades.has(what) else int(sim.cfg.kerne.synergie)


## Warum sich das jetzt nicht kaufen laesst, "" = geht
func step_block(sim: Sim, p: int, what: String) -> String:
	if not what in options(sim, p):
		if level(p, what) >= VOLL or what in list[p].synergien: return "Schon freigeschaltet"
		return "Erst die Linie davor auf Stufe 3 bringen" if sim.cfg.upgrades.has(what) else "Dafür müssen beide Linien auf Stufe 3 sein"
	var missing := cost(sim, p, what) - list[p].kerne
	return "" if missing <= 0 else "Nicht genug Kerne"


func _upgrade(sim: Sim, p: int, what: String) -> void:
	var a := list[p]
	var price_ := cost(sim, p, what)
	a.kerne -= price_
	var kind := what
	if sim.cfg.upgrades.has(what):
		a.levels[what] = level(p, what) + 1
		kind = sim.cfg.upgrades[what].stufen[a.levels[what] - 1].schaltet_frei
	else: a.synergien.append(what)
	sim.event.emit("upgrade", {"spieler": p, "teil": what, "stufe": a.levels.get(what, 0), "bauteil": kind, "name": sim.cfg.bauteile[kind].name, "kerne": price_})
	_grow_hero(sim, p)


## Der Held waechst mit: je eine Stufe fuer die erste und zweite volle Linie und den ersten Synergie-Turm.
func _grow_hero(sim: Sim, p: int) -> void:
	var a := list[p]
	var due := mini(1, a.synergien.size())
	var full := 0
	for l: String in a.levels: if a.levels[l] >= VOLL: full += 1
	due += mini(2, full)
	while a.held < mini(due, sim.cfg.held_stufen.size()):
		var st: Dictionary = sim.cfg.held_stufen[a.held]
		a.held += 1
		var h := sim.heroes.by_player(p)
		var top := Heroes.max_hp(sim, h)
		for w: String in st.wirkungen: a.boni[w] = a.boni.get(w, 0.0) + st.wirkungen[w]
		if h.present(): h.hp += Heroes.max_hp(sim, h) - top
		sim.event.emit("held_stufe", {"spieler": p, "stufe": a.held, "name": st.name})


## Jeder bekommt die volle Zahl, auch wer gerade weg ist.
func give_kerne(n: int) -> void:
	for a in list: a.kerne += n


## Darf sich dieser Spieler fuer die Angriffsphase bereit melden? Akt 1: zweite Linie gewaehlt,
## Akt 2: ein Synergie-Turm, Akt 3: zwei.
func phase_free(sim: Sim, p: int) -> bool:
	return list[p].levels.size() >= 2 if sim.act == 1 else list[p].synergien.size() >= mini(2, sim.act - 1)


## Kerne bis zur Bedingung dieses Akts: [alle zusammen, davon noch nicht ausgegeben]
func phase_cost(sim: Sim, p: int) -> Array[int]:
	var a := list[p]
	var have: Array = a.levels.values()
	var out: Array[int] = [0, 0]
	var goal := mini(sim.act, 3)
	for at in 3 if goal == 3 else 2:
		var line: String = a.levels.keys()[at] if at < have.size() else ""
		for nr in range(1, VOLL + 1):
			if goal == 1 and at == 1 and nr > 1: break
			var n := int(sim.cfg.kerne["linie_%d" % (at + 1)]["stufe_%d" % nr])
			out[0] += n
			if line == "" or have[at] < nr: out[1] += n
	for n in goal - 1:
		out[0] += int(sim.cfg.kerne.synergie)
		if a.synergien.size() <= n: out[1] += int(sim.cfg.kerne.synergie)
	return out


## So nah ist die Angriffsphase, 0 bis 1: Anteil der Kerne dieses Akts, die schon da sind. Der langsamste
## Spieler zaehlt. Danach richtet sich die Daemmerung.
func phase_near(sim: Sim) -> float:
	var k: Dictionary = sim.cfg.kerne
	var need := 0
	var goal := mini(sim.act, 3)
	if goal == 1: need = int(k.linie_1.stufe_1 + k.linie_1.stufe_2 + k.linie_1.stufe_3 + k.linie_2.stufe_1)
	elif goal == 2: need = int(k.linie_2.stufe_2 + k.linie_2.stufe_3 + k.synergie)
	else: need = int(k.linie_3.stufe_1 + k.linie_3.stufe_2 + k.linie_3.stufe_3 + k.synergie)
	var least := 1.0
	for p in list.size():
		if not list[p].away: least = minf(least, 1.0 - maxf(0.0, phase_cost(sim, p)[1] - list[p].kerne) / maxf(1.0, need))
	return maxf(0.0, least)


## Alle, die noch mitspielen, sind bereit fuer die Angriffsphase.
func all_voted() -> bool:
	for a in list: if not a.away and not a.vote: return false
	return true


func new_act() -> void:
	for a in list: a.vote = false


# --- Arbeiter ----------------------------------------------------------------

## Mit "arbeiter" = 0 unter "schalter" gibt es keine, auch nicht aus Rollen.
func workers(sim: Sim, p: int) -> int:
	if sim.cfg.schalter.arbeiter <= 0: return 0
	return list[p].bought + int(effect(sim, p, "gratis_arbeiter"))


func worker_price(sim: Sim, p: int) -> float:
	return (sim.cfg.wirtschaft.arbeiter_kosten + sim.cfg.wirtschaft.arbeiter_aufpreis * list[p].bought) * scale()


## Ertrag aller Arbeiter eines Spielers pro Minute, vor dem Teilen
func worker_yield(sim: Sim, p: int) -> float:
	return workers(sim, p) * sim.cfg.wirtschaft.arbeiter_ertrag * scale() * (1.0 + effect(sim, p, "arbeiter_ertrag"))


## So viel kommt bei Spieler p pro Minute von allen Arbeitern an, wenn alle leben.
func income(sim: Sim, p: int) -> float:
	if active() == 1: return worker_yield(sim, p)
	var sum := 0.0
	for o in list.size():
		if not list[o].away: sum += worker_yield(sim, o) * (0.5 if o == p else 0.5 / (active() - 1))
	return sum


# --- Einnahmen ---------------------------------------------------------------

## Schulden behalten die Haelfte jeder Einnahme ein, bis sie bezahlt sind.
func _pay(p: int, amount: float) -> void:
	var a := list[p]
	var back := minf(a.debt, amount * 0.5)
	a.debt -= back
	a.gold += amount - back


## Wer lebt, bekommt etwas. Der Anteil toter Spieler geht an die anderen.
func _living(sim: Sim) -> Array[int]:
	var out: Array[int] = []
	for h in sim.heroes.list: if h.present(): out.append(h.player)
	return out


## Anteil am Gold eines Gegners, wenn so viele Spieler leben
func kill_share(sim: Sim, p: int, living: int) -> float:
	return (1.0 + effect(sim, p, "kopfgeld")) / maxi(1, living)


func kill_gold(sim: Sim, amount: float) -> void:
	var living := _living(sim)
	for p in living:
		var part := amount * kill_share(sim, p, living.size())
		list[p].from_kills += part
		_pay(p, part)


func tick(sim: Sim) -> void:
	var any := false
	for p in list.size(): if not list[p].away and workers(sim, p) > 0: any = true
	if not any: return
	var living := _living(sim)
	if living.is_empty(): return
	var parts := PackedFloat32Array()
	parts.resize(list.size())
	var lost := 0.0
	for p in list.size():
		if list[p].away: continue
		var part := income(sim, p) / 60.0 * Sim.DT
		if p in living: parts[p] = part
		else: lost += part
	for p in living:
		var got := parts[p] + lost / living.size()
		list[p].from_workers += got
		_pay(p, got)


# --- Bank --------------------------------------------------------------------

func credit_limit(sim: Sim, p: int) -> float:
	return sim.cfg.wirtschaft.kredit_grenze * scale() * (1.0 + effect(sim, p, "kredit_grenze"))


# --- Befehle -----------------------------------------------------------------

## "" = erledigt, sonst der Grund als Text.
func command(sim: Sim, c: Dictionary) -> String:
	var p: int = c.get("player", 0)
	var a := list[p]
	match c.type:
		"arbeiter":
			if sim.cfg.schalter.arbeiter <= 0: return "Arbeiter sind abgeschaltet"
			var cost := worker_price(sim, p)
			if a.gold < cost: return "Nicht genug Gold für einen Arbeiter"
			a.gold -= cost
			a.bought += 1
			sim.event.emit("arbeiter", {"spieler": p, "anzahl": workers(sim, p), "kosten": cost})
		"upgrade":
			if not sim.cfg.upgrades.has(c.teil) and not sim.cfg.bauteile.get(c.teil, {}).has("aus"): return "Dieses Upgrade gibt es nicht"
			var why := step_block(sim, p, c.teil)
			if why != "": return why
			_upgrade(sim, p, c.teil)
		"einheiten_upgrade":
			# "an" = false nimmt die Bereitschaft zurueck, solange noch jemand fehlt.
			var an: bool = c.get("an", true)
			if sim.waiting:
				# Vor dem Anfang: Alle melden sich fertig mit dem Aufbau.
				if a.vote == an: return ""
				a.vote = an
				sim.event.emit("bereit_start" if an else "bereit_zurueck", {"spieler": p})
				sim.check_start()
				return ""
			var boss := sim.stage == Sim.Stage.BUILD      # der Boss wartet, bis alle ihre Tuerme gesetzt haben
			if not boss and not sim.defending() or a.vote == an: return ""
			if not an:
				a.vote = false
				sim.event.emit("bereit_zurueck", {"spieler": p})
				return ""
			if not boss and not phase_free(sim, p): return "Erst die zweite Turmlinie wählen" if sim.act == 1 else "Erst den %s Synergie-Turm freischalten" % ("ersten" if sim.act == 2 else "zweiten")
			a.vote = true
			sim.event.emit("bereit_boss" if boss else "einheiten_upgrade", {"spieler": p})
			sim.check_production()
		"kaufen":
			if not sim.attacking(): return "Einheiten gibt es erst in der Angriffsphase"
			if not sim.cfg.bauteile.get(c.kind, {}).has("einheit"): return "Das bringt keine Einheit"
			if not unlocked(sim, p, c.kind): return "%s zuerst freischalten" % sim.cfg.bauteile[c.kind].name
			# Fehlt Gold, kommt sie in dieselbe Warteschleife wie vorgemerkte Tuerme, siehe BauQueue.
			if not buy(sim, p, c.kind):
				if a.orders.size() >= MOST_ORDERS: return "Mehr als %d Einheiten warten nicht" % MOST_ORDERS
				a.orders.append([sim.queue.next_number(), c.kind])
		"abbestellen": a.orders = a.orders.filter(func(o: Array) -> bool: return o[1] != c.kind)
		"kredit":
			if sim.cfg.schalter.bank <= 0: return "Die Bank ist abgeschaltet"
			if a.debt > 0.0: return "Erst den laufenden Kredit abbezahlen"
			var sum := credit_limit(sim, p)
			a.gold += sum
			a.debt = sum * (1.0 + sim.cfg.wirtschaft.zins)
			sim.event.emit("kredit", {"spieler": p, "gold": sum, "schulden": a.debt})
		"tilgen":
			if a.debt <= 0.0: return "Du hast keine Schulden"
			var back := minf(a.gold, a.debt)
			a.gold -= back
			a.debt -= back
			if a.debt < 0.01: a.debt = 0.0
			sim.event.emit("getilgt", {"spieler": p, "gold": back, "schulden": a.debt})
		"rolle":
			if not roles: return "Rollen sind abgeschaltet"
			if a.role != "" or not sim.cfg.rollen.has(c.rolle): return "Du hast schon eine Rolle"
			a.role = c.rolle
			sim.event.emit("rolle", {"spieler": p, "rolle": c.rolle})
			sim.refresh_heroes()
		"karte":
			if not c.karte in a.offer: return "Diese Karte steht nicht zur Wahl"
			_take(sim, p, c.karte, false)
		"gold_geben":
			var to: int = c.an
			if to == p or to < 0 or to >= list.size() or list[to].away: return "Dieser Spieler ist nicht da"
			var sum := floorf(minf(c.menge, a.gold))
			if sum < 1.0: return "Du hast kein Gold zum Verschenken"
			a.gold -= sum
			list[to].gold += sum
			sim.event.emit("gold_geschenkt", {"spieler": p, "an": to, "gold": sum})
	return ""


# --- Karten ------------------------------------------------------------------

## Drei verschiedene Karten je Spieler: zwei passen zur Rolle, eine ist aus dem Rest.
func deal(sim: Sim) -> void:
	for a in list:
		var own: Array[String] = []
		var rest: Array[String] = []
		for k: String in sim.cfg.karten:
			if sim.cfg.karten[k].wirkung == "kredit_grenze" and sim.cfg.schalter.bank <= 0: continue
			if sim.cfg.karten[k].wirkung == "arbeiter_ertrag" and sim.cfg.schalter.arbeiter <= 0: continue
			if sim.cfg.karten[k].rolle == a.role: own.append(k)
			else: rest.append(k)
		a.offer.clear()
		for i in 3:
			var pool := own if i < 2 and not own.is_empty() else rest
			a.offer.append(pool.pop_at(sim.rng.randi() % pool.size()))
	# Wer gerade weg ist, bekommt eine zufaellige Karte und steht beim Zurueckkommen nicht schlechter da.
	for p in list.size(): if list[p].away: _take_random(sim, p)


func _take(sim: Sim, p: int, card: String, by_time: bool) -> void:
	var a := list[p]
	sim.event.emit("karte", {"spieler": p, "karte": card, "angebot": a.offer.duplicate(), "zeit_abgelaufen": by_time})
	a.cards.append(card)
	sim.slow_old = true
	a.offer.clear()
	sim.refresh_heroes()


func all_chosen() -> bool:
	for a in list: if not a.offer.is_empty(): return false
	return true


## Bedenkzeit vorbei: Wer nicht gewaehlt hat, bekommt eine zufaellige Karte.
func choose_rest(sim: Sim) -> void:
	for p in list.size():
		_take_random(sim, p)


func _take_random(sim: Sim, p: int) -> void:
	var o := list[p].offer
	if not o.is_empty(): _take(sim, p, o[sim.rng.randi() % o.size()], true)
