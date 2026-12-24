# HealCompass

## 1.7.5 (2026-12-24)

- Updated license / Lizenz aktualisiert

## 1.7.4 (2026-12-19)

- Window

## 1.7.3 (2026-12-19)

- Fix unit menu on Shift/Ctrl/Alt + right click, release can be GitHub-only for testing / Einheitenmenü auf Umschalt/Strg/Alt + Rechtsklick behoben, Release wahlweise nur auf GitHub zum Testen

## 1.7.2 (2026-12-17)

- Author is now CompassFamilyDev / Autor ist jetzt CompassFamilyDev

## 1.7.1 (2026-12-17)

- Fix Cooldown Manager, keep aura icons in one row, shared defensives count

## 1.7.0 (2026-12-15)

- Add cooldown bar, defensive cooldowns and unit menu (1.7.0)

## 1.6.7 (2026-12-13)

- Small improvements and fixes / Kleine Verbesserungen und Fehlerbehebungen

## 1.6.6
English
- New: Icons page: HoTs and shields, own buffs and debuffs each have their own on/off, count, size, corner, growth direction and offset
- New: own buffs group (off by default) for your own buffs such as raid buffs
- New: separate Party and Raid pages: size, growth and sorting are set separately; the raid uses the party style by default, turn off "Style like party" to give it its own bar colour, name position, scale, font size and fine-tuning
- New: the preview switches between party and raid by itself and always shows every icon slot, so size, count and position can be checked right away
- Changed: simpler menu: the Quick start and Look pages and the "Advanced options" switch are gone; rarely used options sit under "Fine-tuning"
- Changed: the HoT icons show only what Blizzard marks for raid frames, no long buffs
- Changed: Indicators page points to the Icons page for icon settings
- Changed: party and raid keep the same screen position, even with different scales
- Fixed: text on the Indicators page ran out of the window

Deutsch
- Neu: Seite „Symbole“: HoTs und Schilde, eigene Buffs und Debuffs mit eigenem An/Aus, Anzahl, Größe, Ecke, Wachstumsrichtung und Versatz
- Neu: Gruppe „Eigene Buffs“ (standardmäßig aus) für deine eigenen Buffs wie Raidbuffs
- Neu: getrennte Seiten „Gruppe“ und „Schlachtzug“: Größe, Wachstum und Sortierung getrennt einstellbar; der Schlachtzug nutzt standardmäßig den Stil der Gruppe, mit „Stil wie Gruppe“ aus bekommt er eigene Balkenfarbe, Namensposition, Skalierung, Schriftgröße und Feinheiten
- Neu: Die Vorschau wechselt selbst zwischen Gruppe und Schlachtzug und zeigt immer alle Symbolplätze, damit Größe, Anzahl und Position sofort prüfbar sind
- Geändert: einfacheres Menü: Die Seiten „Schnellstart“ und „Aussehen“ sowie der Schalter „Erweiterte Optionen“ sind weg; selten genutzte Optionen stehen unter „Feinheiten“
- Geändert: Die HoT-Symbole zeigen nur, was Blizzard für Raidrahmen vorsieht, keine langen Buffs
- Geändert: Die Seite „Anzeigen“ verweist für Symbol-Einstellungen auf die Seite „Symbole“
- Geändert: Gruppe und Schlachtzug behalten dieselbe Bildschirmposition, auch mit unterschiedlicher Skalierung
- Behoben: Text auf der Seite „Anzeigen“ lief aus dem Fenster

## 1.6.0
English
- Fixed: "auras cannot be accessed when secret" errors; auras are now drawn by Blizzard's aura containers
- New: name position can be chosen
- New: HoTs sit bottom right, debuffs top right
- New: Shift+drag the bar above the frames to move them
- New: sort order "My order" (main tanks first, /hc order)
- Languages split into one file per client language

Deutsch
- Behoben: Fehler „Auras cannot be accessed when secret“; Auren zeichnet jetzt Blizzards AuraContainer
- Neu: Position des Namens wählbar
- Neu: HoTs unten rechts, Debuffs oben rechts
- Neu: Leiste über den Rahmen mit Umschalt+Ziehen verschieben
- Neu: Sortierung „Meine Reihenfolge“ (Haupttanks zuerst, /hc order)
- Sprachen auf je eine Datei pro Clientsprache aufgeteilt

## 1.5.2
English
- Fixed: players moved into an empty raid group during combat now get a frame
- Fixed: a profile picked by hand is no longer replaced on every group change
- Fixed: private auras follow the option and frame size right away (or after combat)
- Fixed: click bindings update when a profile with another Clique setting loads or a profile is reset
- Fixed: an outdated profile switch is no longer applied after combat
- Fixed: a second ready check is no longer hidden by the timer of the first
- Fixed: preview frames stayed on screen after closing the settings
- Changed: the HoT icons no longer show long buffs, only what Blizzard marks for raid frames

Deutsch
- Behoben: Spieler, die im Kampf in eine leere Raidgruppe kommen, bekommen jetzt einen Rahmen
- Behoben: Ein von Hand gewähltes Profil wird nicht mehr bei jeder Gruppenänderung ersetzt
- Behoben: Private Auren übernehmen Option und Rahmengröße sofort (bzw. nach dem Kampf)
- Behoben: Klickbelegungen werden aktualisiert, wenn ein Profil mit anderer Clique-Einstellung geladen oder ein Profil zurückgesetzt wird
- Behoben: Ein veralteter Profilwechsel wird nach dem Kampf nicht mehr ausgeführt
- Behoben: Ein zweiter Bereitschaftscheck wird nicht mehr vom Timer des ersten ausgeblendet
- Behoben: Vorschau-Rahmen blieben nach dem Schließen der Einstellungen sichtbar
- Geändert: Die HoT-Symbole zeigen keine langen Buffs mehr, nur noch was Blizzard für Raidrahmen vorsieht

## 1.5.1
English
- Fixed: frames could be shown as a staircase in dungeons and timewalking

Deutsch
- Behoben: Rahmen konnten in Dungeons und Zeitwanderungen als Treppe angezeigt werden

## 1.5.0
English
- Simpler settings: Look and Indicators now show only the important options; everything else is under "Advanced options" (bottom left)
- Fixed: when the leader converts the group to a raid, the Raid profile is now loaded (also inside dungeons)
- Fixed: a raid with only one group keeps the normal party size instead of stretching the bars

Deutsch
- Einfachere Einstellungen: Aussehen und Anzeigen zeigen nur noch das Wichtigste, alles andere unter „Erweiterte Optionen“ (unten links)
- Behoben: Wenn der Gruppenleiter auf Schlachtzug umstellt, wird jetzt das Raid-Profil geladen (auch im Dungeon)
- Behoben: Ein Schlachtzug mit nur einer Gruppe behält die normale Gruppengröße, statt die Balken zu strecken

## 1.4.1
English
- Removed the layout presets from the quick start
- Closing the settings now always ends the preview and locks the frames
- Fixed: "Other (world, PvP)" text on the Profiles page was covered by its button

Deutsch
- Vorlagen aus dem Schnellstart entfernt
- Schließen der Einstellungen beendet jetzt immer die Vorschau und sperrt die Rahmen
- Behoben: Text „Sonstiges (Welt, PvP)“ auf der Profil-Seite wurde vom Button verdeckt

## 1.4.0
English
- New: anchor bar with a lock above the frames: click the lock, drag the bar, click again to lock (can be hidden)
- New: raid is sorted strictly by group, one column per group
- New: fixed total raid size: bars resize automatically, so 2 groups fill the same width as 8

Deutsch
- Neu: Anker-Leiste mit Schloss über den Rahmen: Schloss anklicken, Leiste ziehen, wieder sperren (ausblendbar)
- Neu: Schlachtzug strikt nach Gruppen sortiert, eine Spalte pro Gruppe
- Neu: feste Gesamtgröße im Schlachtzug: Balken passen sich automatisch an, 2 Gruppen füllen dieselbe Breite wie 8

## 1.3.0
English
- New: profiles. Save all settings including the frame position as named profiles (e.g. M+, Raid) and switch with one click
- New: automatic profile switching for Dungeon/M+, Raid and Other (world, PvP)
- New: /hc profile <name> loads a profile
- Your existing settings become the "Default" profile; click-casting stays per specialization

Deutsch
- Neu: Profile. Alle Einstellungen inklusive Rahmenposition als benannte Profile speichern (z. B. M+, Raid) und mit einem Klick wechseln
- Neu: automatischer Profilwechsel für Dungeon/M+, Schlachtzug und Sonstiges (Welt, PvP)
- Neu: /hc profile <Name> lädt ein Profil
- Deine bisherigen Einstellungen werden zum Profil „Default“; Klickzauber bleiben pro Spezialisierung

## 1.2.2
- Fixed: overlapping options on the General page / Behoben: überlappende Optionen auf der Seite Allgemein

## 1.2.1
- Fixed: sliders (e.g. font size) did not save their value / Behoben: Schieberegler (z. B. Schriftgröße) haben den Wert nicht übernommen
- Changed: "Background" now controls the empty part of the bar (missing health) / Geändert: „Hintergrund“ steuert jetzt den leeren Teil des Balkens (fehlendes Leben)

## 1.2.0
- New: minimap button (left-click settings, right-click preview, drag to move), can be turned off / Neu: Minimap-Button (Linksklick Einstellungen, Rechtsklick Vorschau, ziehen zum Verschieben), abschaltbar
- Preview now shows dispellable and non-dispellable debuffs, so "Only debuffs I can dispel" can be tried without a group / Vorschau zeigt jetzt bannbare und nicht bannbare Debuffs, damit „Nur Debuffs, die ich bannen kann" ohne Gruppe testbar ist

## 1.1.0
- New: mouse wheel up/down can be bound (with Shift/Ctrl/Alt) / Neu: Mausrad hoch/runter belegbar (auch mit Shift/Strg/Alt)
- New: number of raid groups shown (1-8) / Neu: Anzahl der angezeigten Schlachtzugsgruppen (1-8)
- Fixed: moving the frames. Unlock now shows a large green box you can drag / Behoben: Verschieben. Entsperren zeigt jetzt einen großen grünen Rahmen zum Ziehen

## 1.0.1
- Fixed: Lua error "attempt to call a nil value" when the frames are created (party, raid and preview)
- Behoben: Lua-Fehler „attempt to call a nil value“ beim Erstellen der Rahmen (Gruppe, Schlachtzug, Vorschau)

## 1.0.0
**English**
- First release: party and raid frames with built-in click-casting (all 5 mouse buttons x Shift/Ctrl/Alt, saved per spec)
- Spell picker and drag & drop from the spellbook, smart defaults per healer class
- Incoming heals, shields, heal absorbs, your HoTs, debuffs, dispel colouring, boss mechanics (private auras)
- Role icon, target highlight, aggro line, ready check, raid markers, out-of-range fading
- Presets: Dungeon, Raid, Compact; live preview with invented players
- Built for Midnight secret values; Clique support; all WoW client languages

**Deutsch**
- Erste Version: Gruppen- und Schlachtzugsrahmen mit eingebautem Klickzauber (alle 5 Maustasten x Shift/Strg/Alt, pro Spezialisierung gespeichert)
- Zauberauswahl und Drag & Drop aus dem Zauberbuch, sinnvolle Standardbelegung je Heilerklasse
- Eingehende Heilung, Schilde, Heilabsorption, eigene HoTs, Debuffs, Dispel-Färbung, Boss-Mechaniken (private Auren)
- Rollensymbol, Ziel-Hervorhebung, Aggro-Linie, Bereitschaftscheck, Zielmarkierungen, Ausblenden außer Reichweite
- Vorlagen: Dungeon, Schlachtzug, Kompakt; Live-Vorschau mit erfundenen Spielern
- Für die Secret Values von Midnight gebaut; Clique-Unterstützung; alle WoW-Client-Sprachen
