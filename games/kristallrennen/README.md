# Kristallrennen in ein eigenes Spiel einbauen

## 1. Das Beispiel ausprobieren

Öffne das erzeugte `Kristallrennen/project.godot` im Godot-Projektmanager. Im Editor unter **Debug → Customize Run Instances** zwei Instanzen aktivieren. Alternativ zweimal die ausführbare Godot-Datei mit `--path` und dem Projektordner starten.

Drücke F5. Wähle im ersten Fenster **Spiel hosten** und danach im anderen **Beitreten**. Der Host ist mintgrün, der Gast korallenrot. Klicke ins gewünschte Fenster und steuere mit WASD. Mit der Leertaste bewegst du dich kurz schneller. Die Figuren blockieren sich bei Kontakt. Wer zuerst fünf Kristalle sammelt, gewinnt. Für eine neue Runde beide Fenster schließen und erneut starten.

Der Starter verbindet zwei lokale Prozesse über 127.0.0.1 und UDP-Port 17483. Das große Labor nutzt einen anderen Port. Falls du die Beispielszene im Framework-Projekt öffnest, nutze F6. F5 öffnet dort das große Labor.

### Spielerzustände im Kristallrennen

Halte **V** und bewege dich mit WASD. Lass V los und drücke **F**. Die Figur schwebt drei Sekunden knapp über dem Boden und kann dabei Kristalle sammeln. **Esc** sperrt die eigene Steuerung, während die Partie weiterläuft. Drücke erneut Esc, um zurückzukehren. Der Flugtimer läuft auch im Menü weiter. Die Anzeige unter dem Punktestand zeigt beide Spielermodi und die eigene Restzeit.

Öffne `scenes/collector/player.tscn`, wähle **ReplayDriver** und klappe im Inspector **Model** und **State** auf. Das Modell verwendet den gemeinsamen Zustandsmanager. Jede Figur hat ihren eigenen Zustand. Im Starter liegen die Regeln hier.

| Datei | Hier änderst du … |
|---|---|
| `game/player/states/flying.gd` | Dauer, Höhe, Tempo und Cooldown |
| `game/player/states/sneaking.gd` | Schleichtempo und Zähler |
| `game/player/states/movement.gd` | normale Bewegung |
| `game/player/states/in_menu.gd` | Verhalten bei gesperrter Eingabe |
| `game/player/player_state.gd` | Reihenfolge und Registrierung |
| `game/player/player_model.gd` | spielbezogene Schema-Kennung und optionale Übergangsregeln |
| `mimico/systems/state_machine/` | gemeinsame Verwaltung, Snapshot-Felder und Timer |

**Neuen Modus ausprobieren**

1. Dupliziere `sneaking.gd` im Godot-Dateisystem als `aiming.gd`. Ändere in der Kopie `action` zu `&"aim"`, `button` zu 8 und alle Vorkommen von `sneak_ticks` zu `aim_ticks`. Stelle zum Beispiel `movement.speed = 1.0` ein.
2. Füge in `game/player/player_state.gd` am Ende der Liste `modes` eine Zeile mit `preload("states/aiming.gd").new(),` hinzu.
3. Lege in der Input Map die Aktion `aim` mit der Taste R an. Starte beide Fenster neu und halte R beim Gehen. Das HUD sollte `aiming` anzeigen.

Der Name kommt aus dem Dateinamen. Die erste Position ist der Grundzustand, die zweite das Menü. Der erste passende Wechselwunsch gewinnt. `wants_enter()` prüft die Eingabe, `can_enter()` die Freigabe. `enter()` und `exit()` laufen beim Wechsel, `step()` nur im aktiven Modus. `finished()` führt zurück zum Grundzustand. Für zusätzliche direkte Übergänge kannst du im Spielmodell `allows_transition()` überschreiben und `request()` verwenden.

Die Regeln sind geteilt. Individuelle Werte gehören in `fields` oder `timers`. Lies sie über `state.value()` und schreibe sie mit `state.set_value()`. Der Manager speichert diese Ganzzahlen automatisch für Korrekturen und Replay. Timer zählen bis null. Eine Anmeldung neuer Felder ändert die Layoutkennung. Verwende auf allen Peers denselben Spielstand. Treffer, Sounds und andere einmalige Auswirkungen gehören außerhalb von step.

## 2. Den Ablauf im Editor sehen

Öffne `scenes/collector/game.tscn`. Die folgenden Nodes sind bereits in der Szene gespeichert.

```text
Collector                       game.gd
├── StateManager                GameStateManager
│   ├── ServerSimulation        verbindliche Bewegung
│   └── ClientView              Prediction und Interpolation
├── Arena                       Boden und vier Grenzen
├── Mint / Coral                zwei Instanzen von player.tscn
├── Crystal                     Area3D
│   └── Entity                  crystal.gd
└── HUD                         Punkte und Verbindungsbuttons
```

Wähle unter HUD/Buttons den Host-Button und öffne das Signal `pressed`. Es führt zu `_host()`. Der zweite Button führt zu `_join()`. Sobald der Gast verbunden ist, richtet `_start()` in beiden Fenstern dieselben Spieler ein. Nur der jeweilige Besitzer liefert Eingaben über `_sample()`. Die Zuordnung erfolgt nach der Rollenwahl in `_register()`.

Öffne `player.tscn`. Am PlayerController findest du die Verweise auf Body, PredictionBody, Actor, Input und ReplayDriver. Der Server bewegt Body. Der Gast verwendet für seine Figur PredictionBody. Actor zeigt das Ergebnis an. Nur Body liegt auf Kollisionsschicht 2. Der Kristall überwacht diese Schicht auf dem Server. Beide Bewegungskörper prüfen die Arena auf Schicht 1 und PlayerContact auf Schicht 6.

### Eingaben und Bestätigungen im Kristallrennen

Öffne in `player.tscn` den Node **Input**. Die beiden Schalter haben getrennte Aufgaben.

- **Has Input Process** bestimmt die Quelle der Eingaben. Hier ist es aktiv. Der InputManager sendet pro lokalem Physiktick das Signal `input_process(delta)`. Erst nach der Rollenwahl verbindet `game.gd` in `_start()` dieses Signal des eigenen Spielers mit `_sample()`. Deshalb siehst du die Verbindung vor dem Start nicht im Editor.
- **Use Tick Batch Transport** bestimmt die Übertragung. Der Gast sammelt Eingaben und sendet normalerweise alle zwei Ticks ein Paket, bei einem Tastenwechsel sofort. Die lokalen Eingaben des Hosts stehen der Simulation direkt zur Verfügung.

Unter **Projekt → Projekteinstellungen → Input Map** kannst du jede Belegung ändern. Wähle neben einer Aktion das Pluszeichen und drücke die gewünschte Taste. Entferne bei Bedarf die alte Belegung. Starte die laufenden Instanzen danach neu. Die Anzeige im Spiel zeigt jeweils die erste Belegung für Bewegung, Dash und Block.

| Aktion | Standard | Wirkung im Kristallrennen |
|---|---|---|
| move_up, move_left, move_down, move_right | W, A, S, D | Bewegen |
| fly | F | Drei Sekunden schweben, danach fünf Sekunden Cooldown |
| sneak | V | Gedrückt halten zum Schleichen |
| toggle_menu | Esc | Lokale Steuerung sperren oder wieder freigeben |
| dash | Leertaste | Kurz beschleunigen |
| block | Rechte Maustaste | Gedrückt halten, um langsamer zu laufen |
| jump, punch, interact, sprint | J, linke Maustaste, E, Umschalt | Eingaben werden übertragen. Die Spielregeln dafür sind offen. |

`_sample()` ruft bei Fensterfokus `_read_actions()` auf. Die Funktion liest die Richtung über `Input.get_vector()`. Das Minuszeichen passt beide Achsen an die Konvention von ControllerInput an. Ohne Fokus werden Richtung und Buttons zurückgesetzt.

```gdscript
command.set_button(Action.BLOCK, Input.is_action_pressed(&"block"))
command.set_button(Action.DASH, Input.is_action_pressed(&"dash"))
```

Jeder Aufruf ändert ein einzelnes Bit in `pressed`. Der Index von 0 bis 31 bleibt auf allen Peers gleich, auch wenn sie verschiedene Tasten verwenden. Im Bewegungsmodell prüft `input.is_button_pressed(block_button)` den Block. Für neue Modi genügen action und button in der Modusdatei sowie die Input Map. Die Bits 0 bis 7 sind bereits belegt. Die exportierten Aktionslisten am InputManager sind für den alternativen Pfad über `_read_devices()` bei deaktiviertem **Has Input Process** gedacht.

#### Welcher Input-Node tickt?

Nach `manager.activate_with_mode(...)` ruft `_register()` vor dem Eintrag im GameManager die Methode `manager.configure_player_input(player.input_manager, owner_id)` auf. Sie setzt den Besitzer des Input-Nodes und den Simulationspeer. Auf einem dedizierten Server (SERVER) ruft sie für alle Netzwerkspieler `make_remote()` auf. HOST und CLIENT verwenden `make_owner()` für die eigene Figur und `make_remote()` für die übrigen. `make_owner()` setzt aus historischen Gründen `is_host = true`, auch beim Gast. `make_remote()` kennzeichnet die fremde Figur. Ob die Instanz die Simulation führt, prüft separat `_owns_simulation()`. Für den normalen Netzwerkspieler bleibt `is_local` aus.

| Fenster | Input-Node | _physics_process nach dem Beitritt |
|---|---|---|
| Host | Mint/Input | lokal, ruft über das Signal _sample auf |
| Host | Coral/Input | remote, liest die Eingabewarteschlange |
| Gast | Mint/Input | deaktiviert, Darstellung über Serverdaten |
| Gast | Coral/Input | lokal, ruft über das Signal _sample auf und sendet Befehle |

Setze einen Haltepunkt in `game.gd` bei `_sample()`. Prüfe `local_player.name` und gehe im Aufrufstapel zu `InputManager._physics_process()`. Bei einem Halt in `_consume_remote()` bist du dagegen beim Host auf Coral/Input. Prüfe im Remote-Szenenbaum den Node-Pfad und die ausgewählte Debug-Instanz. Vor dem Beitritt sind die Rollen noch nicht zugewiesen.

#### Wann wartet der Gast auf ein ACK?

Der Server bestätigt die letzte **verarbeitete** Eingabenummer. ClientView reicht diese Bestätigung an die Input-History weiter. Die History entfernt bestätigte Befehle aus `pending`. Die übrigen kann der Gast nach einer Korrektur erneut simulieren.

Die Zeile mit `waiting_for_ack` wird im lokalen Zweig ausgewertet. Der Wert wird erst beim vernetzten Besitzer ohne eigene Simulationsautorität im Batch-Modus mit mindestens 240 offenen Befehlen wahr. Bei 60 Hz entspricht das ausgehend von einer leeren History rund vier Sekunden ohne Fortschritt. Dann bleibt die lokale Eingabenummer stehen. Der InputManager fragt weiterhin Eingaben ab und sendet vorhandene Befehle erneut. Sobald Platz frei wird, zählt er weiter.

Für den normalen Betrieb beobachte beim Gast unter **Coral → Input → Input History** die Werte `last_ack` und `pending`. Die Bestätigung sollte steigen, die Zahl offener Befehle klein bleiben. Beim Host ist für den Gast **Coral → Input → Input Queue → Ack** aussagekräftig.

### Bewegung und Prediction

Der Server benötigt für den ReplayDriver nur Body mit CollisionShape3D. Für lokale Prediction weise am PlayerController zusätzlich einen eigenen PredictionBody mit passender Form zu. Beide Rollen verwenden `CharacterBody3D.move_and_slide()`. Ohne separaten PredictionBody zeigt der Client die bestätigten Bewegungen aus dem Snapshot-Puffer an. Im Kristallrennen ist Prediction für den Gast eingerichtet.

### Kollisionen am eigenen Spieler

Im Inspector unter **Collision → Layer** wählst du, auf welchen Schichten andere den Körper finden. **Mask** bestimmt, welche Schichten er selbst prüft. Die Kästchen zählen ab 1. Der gespeicherte Wert 0 bedeutet, dass kein Kästchen aktiv ist. Ein Körper mit leerem Layer und aktiver Maske kann bei `move_and_slide()` trotzdem an einer Wand stoppen.

| Node im Kristallrennen | Layer im Inspector | Mask im Inspector |
|---|---|---|
| Boden und Wände | 1 | 1 |
| Body | 2 | 1, 6 |
| Body/PlayerContact | 6 | keine |
| PredictionBody | keine | 1, 6 |
| Crystal (Area3D) | keine | 2 |

Der Host bewegt beide Bodies verbindlich und zeigt seine Figur direkt an. Der Gast bewegt seinen eigenen PredictionBody mit lokalen Eingaben. Nach einer Korrektur setzt er die Vorhersage auf den bestätigten Stand und spielt noch offene Eingaben erneut ab. Die andere Figur sieht er über interpolierte Serverdaten. Der Kristall erkennt nur Body. Nur die Simulationsautorität vergibt Punkte.

Unter `StateManager/ClientView` ist **Sync Player Bodies** aktiv. Der Gast setzt die Körper vor der lokalen Vorhersage auf bestätigte Positionen. `Body/PlayerContact` ist ein StaticBody3D mit derselben Kapselform wie Body. Er folgt seinem Elternknoten. Der Server aktualisiert seine Position direkt nach jeder Bewegung, damit der nächste Spieler im selben Tick den aktuellen Kontakt prüft. Der PlayerController nimmt die eigene Kontaktform für Body und PredictionBody per `add_collision_exception_with()` aus. Der Kristall sieht weiterhin nur Body. Halte beim Ändern der Figur auch die Positionen aller drei Shapes gleich.

**Manuell prüfen** – Laufe mit Mint auf Koralle zu und halte die Bewegungstaste gedrückt. Die Figuren sollten aneinander stoppen. Lass die Taste los und wiederhole den Versuch mit Koralle. Im Grundmodus zeigt das HUD in beiden Fenstern `walk` bei horizontaler Bewegung und `idle` im Stand. Der interne Modus heißt weiterhin `movement`. Spezielle Modi wie `sneaking` behalten ihren Namen.

## 3. Die erste eigene Regel

Öffne `scenes/collector/crystal.gd` und ändere `WIN` von 5 auf 3. Starte beide Fenster neu. Für eine andere Route ändere `SPOTS` auf beiden Seiten gleich. Die Punkte bestimmen den nächsten Standort.

Verfolge das Signal `Crystal.body_entered` zu `_on_body_entered()`. Dort prüft der Server die Figur, zählt den Punkt und ruft `mark_dirty()` auf. `capture_state()` liefert die beiden Punktzahlen. Der Gast empfängt sie in `on_apply_state()`. Beide führen `_render()` aus. Der Client sendet nur seine Eingaben. Bei einem zweiten Sammelobjekt braucht dessen Entity eine eigene, auf beiden Peers gleiche ID und eine passende gemeinsame Punkteverwaltung.

## 4. In ein bestehendes Godot-Projekt übernehmen

1. Kopiere den Ordner `mimico/` aus dem Starter in die Wurzel des Spiels. Alternativ erzeugt `python3 tools/create_starter.py --runtime-only /Pfad/zum/Spiel/mimico` aus dem Repository nur den Kern. Der Zielordner muss neu sein.
2. Registriere `res://mimico/common/game_state/game_manager.gd` unter Projekteinstellungen → Globals → Autoload als **GameManager**. Wenn dein Spiel schon einen GameManager oder gleichnamige globale Klassen hat, führe die APIs zuerst zusammen. Pro Spiel darf es nur ein Register geben.
3. Kopiere für den ersten Test zusätzlich die Ordner `game/player/` und `scenes/collector/` aus dem **erzeugten Starter** an dieselben Pfade unter `res://`. Die Pfade in der Quellversion des Frameworks unterscheiden sich. Übernimm auch die 13 Aktionen aus der Input Map des Starters in deine Projekteinstellungen. Öffne game.tscn mit F6.
4. Tausche in player.tscn zuerst das sichtbare Modell unter Actor aus. Lass die Wurzel und die Namen der RPC-Nodes auf beiden Peers gleich. Passe die Kollisionsformen in Body und PredictionBody gemeinsam an.
5. Übernimm StateManager mit seinen beiden Kindern in deine Spielszene. Verwende die bestehende Verbindung deines Spiels, falls vorhanden. Die Buttons und die ENet-Erstellung sind Beispielcode. Aktiviere den Manager mit HOST, CLIENT oder SERVER und registriere die Spieler wie in `_register()` mit denselben Namen und Besitzer-IDs auf allen Peers.
6. Lass den ReplayDriver die Bewegung übernehmen. Ein zweites Bewegungsskript am selben Körper würde die Figur zusätzlich verschieben. Im Beispiel sind `use_replay_model`, `use_tick_batch_transport` und `has_input_process` aktiviert. Die Kamera und die Tastenbelegung gehören zum Spiel.

## 5. Typische Fehler

| Symptom | Prüfen |
|---|---|
| GameManager unbekannt | Autoload-Name und Pfad prüfen, Projekt einmal neu öffnen |
| Duplicate class | Nur eine Kopie der Laufzeitdateien im Projekt halten |
| Gast bewegt sich nur lokal | Auf beiden Seiten dieselben Spielernamen, Input-Node-Pfade und Besitzer-IDs prüfen |
| Punkte stimmen nicht überein | Entity-ID, Serverrolle und das Signal body_entered prüfen |
| Beim Beitreten passiert nichts | Host zuerst starten, zweite Instanz öffnen und Port 17483 freihalten |

Die große Testwelt mit Rollenwechsel, Kampfsystem, Editor-Plugin und Diagnosepanel ist ein separates Beispiel. Die Integration ins vollständige mimico-labyrinth benötigt dessen eigene Szenen und Manager.
