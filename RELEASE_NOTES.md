# HealCompass 1.7.0

## New / Neu
- **Unit menu on right click / Einheitenmenü per Rechtsklick:** Right click on a group member opens the normal Blizzard menu (promote to leader, invite, whisper, ...). *Auto* uses the plain right click, or Shift + right click when a spell is bound to it. Changeable under General > Unit menu. / Rechtsklick auf ein Gruppenmitglied öffnet das normale Blizzard-Menü (Anführer übertragen, Einladen, Flüstern, ...). *Auto* nutzt den normalen Rechtsklick, oder Umschalt + Rechtsklick, wenn dort ein Zauber liegt. Änderbar unter Allgemein > Einheitenmenü.
- **Defensive cooldowns on the frames / Defensiv-Cooldowns auf den Rahmen:** Big and external defensives (e.g. Shield Wall, Pain Suppression) of every member, e.g. the tank, are shown on their frame with the remaining time. New "Defensives" group on the Icons page: size (8-40), count, corner, direction and offset. Preview shows them on the tanks. / Große und externe Defensiv-Cooldowns (z. B. Schildwall, Schmerzunterdrückung) jedes Mitglieds, z. B. des Tanks, erscheinen mit Restzeit auf dessen Rahmen. Neue Gruppe „Defensives“ auf der Seite Icons: Größe (8-40), Anzahl, Ecke, Richtung und Versatz. Die Vorschau zeigt sie bei den Tanks.
- **Cooldown bar / Cooldown-Leiste:** Cooldowns of your own heal spells as a row of icons (swipe, countdown, charges). / Cooldowns deiner eigenen Heilzauber als Icon-Reihe (Sweep, Countdown, Aufladungen).
- New "Cooldowns" page: show/hide, scale, icon size, icons per row, spacing, growth direction, countdown numbers, only in a group. / Neue Seite „Cooldowns“: Anzeigen/Ausblenden, Skalierung, Icon-Größe, Icons pro Reihe, Abstand, Wachstumsrichtung, Countdown-Zahlen, nur in einer Gruppe.
- Live preview next to the test party frames, movable with the mouse. / Live-Vorschau neben den Test-Gruppenrahmen, mit der Maus verschiebbar.
- Spell list in the menu: add (ID, name or drag from the spellbook), remove, reset. Per character and specialization. / Zauberliste im Menü: hinzufügen (ID, Name oder aus dem Zauberbuch ziehen), entfernen, zurücksetzen. Pro Charakter und Spezialisierung.
- Works with secret cooldown values in restricted content. / Funktioniert auch mit geheimen Cooldown-Werten in eingeschränkten Inhalten.
- Translated into all 10 supported languages. / In alle 10 unterstützten Sprachen übersetzt.

## Fixes / Korrekturen
- Fixed spell icons not loading on the cooldown bar. / Spell-Icons der Cooldown-Leiste wurden nicht geladen.
- The hover tooltip now shows the click binding that really applies. / Der Mouseover-Tooltip zeigt jetzt die Klickbelegung, die wirklich gilt.

## Commands / Befehle
- `/hccd` - open the Cooldowns page / Seite „Cooldowns“ öffnen
- `/hccd on` | `off`, `lock` | `unlock`, `add <id|name>`, `remove <id|name>`, `list`, `reset`

## Notes / Hinweise
- Written against the WoW 12.1.7 API. / Gegen die WoW-12.1.7-API geschrieben.
- Defensives are shown through Blizzard's own aura flags (big / external defensive); they appear while the buff is active. / Defensivs werden über Blizzards eigene Aura-Markierungen (groß / extern) angezeigt und erscheinen, solange der Buff aktiv ist.
