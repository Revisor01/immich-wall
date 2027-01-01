# Changelog

Format nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/), Versionen nach [Semantic Versioning](https://semver.org/lang/de/).

## [Unreleased] - 1.1.0

### Hinzugefügt

- Neun Übergänge für neue Bilder: Überblenden, Über Schwarz, Scharfstellen, Heranholen, Wischen, Hereinschieben, Kreis, Jalousie und Kacheln, auf Wunsch jedes Mal ein anderer. Eine kleine Vorschau zeigt, wie es aussieht.
- „Heute vor … Jahren“: Fotos vom selben Tag aus früheren Jahren.
- Fotos nach Jahren und Jahreszeit eingrenzen, auf Wunsch nur Favoriten aus Immich.
- Tagsüber helle, abends dunkle Bilder.
- Bildauswahl mit Namen sichern und mit einem Klick wieder anwenden.
- Im Fokus andere Bilder als sonst, über einen Fokusfilter in den Systemeinstellungen.
- Aktionen für die App „Kurzbefehle“: nächstes und vorheriges Bild, merken, anhalten, Bildauswahl wechseln.
- Apple TV: eigene App mit Wandbild im Vollbild, gleicher Bildauswahl, Übergängen und Beschriftung, auf Wunsch mit Uhrzeit.
- Apple TV: Das Wandbild startet nach einer Ruhezeit von selbst oder gleich beim Öffnen; jede Taste führt zurück.
- Apple TV: Fotos nach Monaten, Alben, Personen, Orte, Favoriten und Suche durchsehen, Videos abspielen, alles auch als Wandbild zeigen.
- Apple TV: Anmelden mit API-Schlüssel oder mit E-Mail und Passwort.
- Apple TV: Fotos vom selben Tag aus früheren Jahren auf dem Startbildschirm.

### Geändert

- Der gewählte Übergang gilt auch, wenn sich das Bild bewegt.
- Ist in macOS „Bewegung reduzieren“ an, laufen nur ruhige Übergänge.
- Leitet die Adresse von Immich auf einen anderen Server um, geht der API-Schlüssel nicht mehr dorthin; die App nennt stattdessen die neue Adresse.

### Behoben

- Schnelles Zurück während des Überblendens hängt nicht mehr das falsche Bild auf.
- „Nie wieder zeigen“ nimmt das Bild auch dann weg, wenn gerade kein neues geladen werden kann.
- Ein einzelnes defektes Foto verhindert den Wechsel nicht mehr.
- Passt ein Album oder eine Person gerade nicht, versucht die App ein anderes.
- Bilder mit gleichem Namen aus verschiedenen Ordnern werden nicht mehr verwechselt.
- Gesperrte Bilder kommen nicht mehr über die gemerkten zurück, und umgekehrt.
- Der Zugang wird nur gesichert, wenn dort wirklich Immich antwortet; Abbrechen bricht die Prüfung ab.
- Neu verbinden setzt die eigenen Einstellungen nicht mehr zurück.
- Ohne Alben in Immich steht dort ein Hinweis statt eines endlosen Ladekreises.
- Nicht mehr gebrauchte Bilddateien werden aufgeräumt.
- Nach einer Reise richtet sich das Kirchenjahr nach der neuen Zeitzone.

## [1.0.0] - 2026-12-30

### Hinzugefügt

- Hintergrundbilder nach dem Kirchenjahr, nach eigenen Schlagwörtern oder beides im Wechsel, mit eigenen Motiven an Feiertagen.
- Bilder aus Immich, aus einem Ordner oder aus den gemerkten.
- Statt nach Motiv auch Fotos bestimmter Personen, aus gewählten Alben oder zufällig aus der ganzen Mediathek.
- Fotos aus Immich auf Wunsch ohne Menschen; bei mehreren Personen einzeln oder alle zusammen.
- Hochformat, Querformat oder beides; Hochformate erscheinen ganz, vor weichem Hintergrund.
- Bei mehreren Bildschirmen überall das gleiche Bild, auf jedem ein anderes oder eins über alle gestreckt.
- Neue Bilder blenden weich über das alte, samt Beschriftung; abschaltbar.
- Auf Wunsch langsame Bewegung im Bild, die im Akkubetrieb ruht.
- Raster aus bis zu neun Bildern, einzeln merkbar und austauschbar.
- Zugang zu Immich in den Einstellungen, geprüft vor dem Sichern.
- Tastenkürzel ab Werk: ⌥⌘N für das nächste Bild, ⌃⌥⌘N zurück, ⌃⌥⌘M merken, ⌃⌥⌘P Pause; alle änderbar.
- Menü mit Vorschau, nächstem und vorherigem Bild, Merken, Sperren und Pause.
- Merken setzt eigene Fotos in Immich auch als Favorit.
- Album, Aufnahmedatum und Ort als Beschriftung auf dem Schreibtisch, in fünf Stilen oder ganz selbst gestaltet.
- Symbol in der Menüleiste zeigt Laden, Vor, Zurück, Merken und Pause, auf Wunsch mit Countdown bis zum nächsten Bild; Sekunden zählt er erst in der letzten Minute.
- Wechselzeit auch mit frei gewähltem Abstand in Minuten, Stunden oder Tagen.
- Oberfläche auf Deutsch und Englisch.
- Hinweise und Links zu Immich und dem Quelltext in den Einstellungen.
- Wechselzeit, Helligkeit, Mindestgröße, Tastenkürzel und Start bei der Anmeldung einstellbar.
