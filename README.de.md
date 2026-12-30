<p align="center">
  <img src="docs/icon.png" alt="Immich Wall" width="128" height="128">
</p>

<h1 align="center">Immich Wall</h1>

<p align="center">
  Deine Fotos aus <a href="https://immich.app">Immich</a> als Hintergrundbild auf dem Mac —<br>
  eine kleine App in der Menüleiste, die auch nur mit Unsplash läuft.
</p>

<p align="center">
  <a href="README.md">English</a> · <b>Deutsch</b>
</p>

<p align="center">
  <img src="docs/desktop.jpg" alt="Schreibtisch mit fünf Fotos im Raster und geöffnetem Menü" width="100%">
</p>

> Inoffiziell. Immich Wall ist ein eigenständiges Projekt und gehört weder zu
> Immich noch zu Unsplash.

## Funktionen

- **Auswahl** — bestimmte Personen, gewählte Alben, Zufall aus der ganzen
  Mediathek oder Motive und Schlagwörter über die Suche von Immich
- **Unsplash** — Sammlungen und Schlagwörter in der App suchen und merken, als
  Ersatz für Immich oder ganz allein
- **Raster** — bis zu neun Fotos je Bildschirm, mit möglichst wenig Beschnitt
- **Mehrere Bildschirme** — überall das gleiche Bild, auf jedem ein anderes
  oder eins über alle gestreckt
- **Beschriftung** — Album, Datum und Ort auf dem Schreibtisch, in fünf Stilen
  oder selbst gestaltet
- **Bewegung** — langsames Schwenken und Zoomen, auf Wunsch nicht im Akkubetrieb
- **Wechsel** — von Minuten bis Tagen, mit Countdown in der Menüleiste
- **Tastenkürzel** — weiter, zurück, merken und Pause von überall
- **Favoriten** — ein gemerktes Foto wird auch in Immich zum Favoriten
- **Kirchenjahr** — auf Wunsch Motive passend zu Zeiten und Feiertagen

## Installieren

Ab macOS 15, auf Apple- und Intel-Macs.

1. Das DMG aus dem [neuesten Release](https://github.com/Revisor01/immich-wall/releases/latest)
   laden und **Immich Wall** in den Ordner Programme ziehen.
2. Öffnen. Den ersten Start blockiert macOS, weil Apple die App noch nicht
   beglaubigt hat: in den Systemeinstellungen unter „Datenschutz & Sicherheit“ auf
   **Dennoch öffnen** klicken. Danach erscheinen die Einstellungen.
3. Adresse und API-Schlüssel von Immich eintragen, einen Schlüssel von Unsplash
   oder beides.

| Dienst | Was du brauchst |
|---|---|
| Immich | Einen API-Schlüssel aus den Kontoeinstellungen mit `asset.read`, `asset.view`, `asset.download`, `album.read`, `person.read` und `face.read`, für Favoriten dazu `asset.update` |
| Unsplash | Den Access Key einer kostenlosen [Unsplash-Anwendung](https://unsplash.com/oauth/applications), anfangs mit 50 Abfragen je Stunde |

## Datenschutz

Die App spricht nur mit deinem Immich-Server und, wenn du es nutzt, mit
Unsplash. Keine Auswertung, kein Konto, kein Dienst dazwischen. Die Schlüssel
liegen in einer Datei auf deinem Mac, die nur dein Benutzer lesen kann.
Menschen erkennt die App auf dem Mac selbst.

## Selbst bauen

Nötig ist Xcode ab Version 26.

```bash
scripts/bauen.sh installieren   # bauen und nach /Applications legen
scripts/bauen.sh dmg            # Abbild zum Weitergeben bauen
swift test
python3 scripts/texte.py        # ist alles übersetzt?
```

## Hilfe und Mitmachen

Fehler und Ideen als [Issue](https://github.com/Revisor01/immich-wall/issues),
Sicherheitslücken vertraulich wie in [SECURITY.md](SECURITY.md). Für Pull
Requests gilt [CONTRIBUTING.md](CONTRIBUTING.md).

## Unterstützen

Die App ist kostenlos und vollständig. Wenn sie dir gefällt, kannst du über
[GitHub Sponsors](https://github.com/sponsors/Revisor01) ein Trinkgeld geben.

## Lizenz

Immich Wall steht unter der [GNU Affero General Public License v3.0](LICENSE).
Die Fotos in den Bildschirmfotos nennt die [englische Fassung](README.md#license).

## Kontakt

Simon Luthe · [mail@simonluthe.de](mailto:mail@simonluthe.de) ·
[simonluthe.de](https://simonluthe.de)
