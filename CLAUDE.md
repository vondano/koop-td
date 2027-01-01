# Koop-TD

Koop-Tower-Defense für 1 bis 6 Spieler: Maze bauen und verteidigen, danach mit Helden und eigenen Einheiten an der Front angreifen, am Ende jedes der drei Akte kommt ein Boss. Stand: Version 0.33.

- **Engine:** Godot 4.7.2 Standard (ohne .NET), GDScript, Compatibility-Renderer.
- **Zuerst lesen:** `LIESMICH.md`. Dort stehen Bedienung, Helden, der genaue Aufbau und alle Änderungen je Version.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `config/` | `balance.json` (alle Startwerte), `grafik.json` (Größen, Licht, Kamera) |
| `sim/` | Spiellogik ohne Grafik, 20 Takte pro Sekunde |
| `netz/` | Mehrspieler (Lockstep, UDP 24555) und Router-Freigabe |
| `view/` | Darstellung und Eingabe, `view/main.tscn` ist die Startszene |
| `view/ui/`, `view/grafik/`, `view/klang/` | Oberfläche, Modelle und Shader (im Code erzeugt), Ton |
| `tests/` | Regeltests, automatische Spieler, Tests mit Maus und Tasten, Bilder |
| `werkzeug/` | Python-Skripte, die die Töne erzeugen |

## Bauen und testen

`godot` steht für die Programmdatei von Godot 4.7.2. Sie und die Exportvorlagen gibt es unter github.com/godotengine/godot/releases.

```
# einmal nach dem Klonen, sonst fehlen Bilder, Schrift und Ton
godot --headless --path . --import
# alle Regeltests, oder nur ein Teil, zum Beispiel: -- logik
godot --headless --path . --script res://tests/run_tests.gd
# automatische Partie: Spieler, Können, Startzahl, Minuten
godot --headless --path . --script res://tests/spieltest.gd -- 2 mittel 1 90
# Exporte, brauchen die Exportvorlagen
mkdir -p build
godot --headless --path . --export-release Linux build/KoopTD.x86_64
godot --headless --path . --export-release Windows build/KoopTD.exe
```

- Wie ein Ansichtstest gestartet wird, steht oben in seiner Datei. Die meisten brauchen einen Ausgabeordner als Argument, sonst hängen sie.
- `heldenwahl`, `bauen`, `steuerung` und `start` ohne `--fixed-fps` starten, `oberflaeche`, `ansicht`, `ton` und `fuzz_view` mit `--fixed-fps 60`. Ansichtstests einzeln laufen lassen, nicht parallel.

## Regeln im Code

1. **Jeder PC rechnet dieselbe Simulation.** In `sim/` nie `randf()`, `sin`, `pow` oder `log`, sondern `rng` und `fest.gd`. Sonst laufen die Spiele auseinander.
2. **Eingaben sind Befehle.** Die Ansicht ändert die Simulation nie direkt, sondern schickt alles über `send()`. Neue Befehle auch in `ALLOWED` in `netz/netz.gd` eintragen, sonst verwirft sie der Host.
3. **Neue Startwerte:** `STAND` in `sim/config.gd` erhöhen, sonst gelten alte, in F1 gespeicherte Werte.
4. **Neue Zustände** müssen in den Vollstand (`sim/abbild.gd`), außer reiner Optik.
5. **Schaden** immer mit Besitzer über `sim.wound()` und `base.hit()`, sonst fehlt er in der Schadensübersicht.

## Arbeitsweise

- Deutsch, per Du, kurz und klar.
- Ideen werden nur gesammelt. Gebaut wird erst, wenn ausdrücklich der Auftrag dazu kommt („bau los“).
- Mehrere Punkte einzeln durchsprechen: ein Vorschlag, die Antwort, dann der nächste.
- Bei größeren Änderungen am Aussehen zuerst ein Bild oder einen Entwurf zeigen.
- Festgelegte Spielregeln nicht ohne Rückfrage ändern. Balancewerte dürfen nach eigenem Ermessen gesetzt werden.
- Eigene Annahmen beim Ausliefern klar als solche nennen.
- Zurzeit nur Linux-Fassungen bauen, Windows nur auf Wunsch.
- Verteidigung und Angriff so getrennt halten, dass jeder Teil später allein laufen könnte.
- Grafik: rau, düster, detailreich, weich gerundete Kanten. Kein Cartoon, keine Umrisslinien.
- Keine Namen, Bilder, Töne oder Figuren aus fremden Spielen übernehmen.
- Dieses Repository soll öffentlich werden: keine privaten Angaben, Zugangsdaten, Spielprotokolle oder Exporte einchecken.

## Ideen und Konzepte

Sie liegen nicht hier, sondern im privaten Repository `obsidian-privat` im Ordner `Spiele/Koop-TD/`: Spielidee, Prototyp-Konzept, Gesamtstand mit Merkliste und die Projektnotizen mit den Ideenlisten. Neue Ideen kommen dorthin, nicht in dieses Repository.
