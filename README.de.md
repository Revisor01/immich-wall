<p align="center">
  <img src="docs/icon.png" alt="Immich Wall" width="128" height="128">
</p>

<h1 align="center">Immich Wall</h1>

<p align="center">
  Deine Fotos aus <a href="https://immich.app">Immich</a> als Hintergrundbild auf dem Mac —<br>
  eine kleine App in der Menüleiste.
</p>

<p align="center">
  <a href="README.md">English</a> · <b>Deutsch</b>
</p>

<p align="center">
  <img src="docs/desktop.jpg" alt="Schreibtisch mit fünf Fotos im Raster und geöffnetem Menü" width="100%">
</p>

> Inoffiziell. Immich Wall ist ein eigenständiges Projekt und gehört nicht
> zu Immich.

## Funktionen

- **Auswahl** — bestimmte Personen, gewählte Alben, Zufall aus der ganzen
  Mediathek oder Motive und Schlagwörter über die Suche von Immich
- **Heute vor … Jahren** — Fotos vom selben Tag aus früheren Jahren
- **Eingrenzen** — nach Jahr, Jahreszeit, Favoriten oder Helligkeit, auch tagsüber
  hell und abends dunkel
- **Fokus und Kurzbefehle** — eine Auswahl sichern und per Fokus oder in der App
  „Kurzbefehle“ umschalten
- **Eigener Ordner** — Bilder aus einem Ordner auf dem Mac und gemerkte Bilder
  mischen sich auf Wunsch dazu
- **Raster** — bis zu neun Fotos je Bildschirm, mit möglichst wenig Beschnitt
- **Mehrere Bildschirme** — überall das gleiche Bild, auf jedem ein anderes
  oder eins über alle gestreckt
- **Beschriftung** — Album, Datum und Ort auf dem Schreibtisch, in fünf Stilen
  oder selbst gestaltet
- **Bewegung** — langsames Schwenken und Zoomen, auf Wunsch nicht im Akkubetrieb
- **Übergänge** — neun Arten, wie ein neues Foto erscheint, oder jedes Mal eine
  andere
- **Wechsel** — von Minuten bis Tagen, mit Countdown in der Menüleiste
- **Tastenkürzel** — weiter, zurück, merken und Pause von überall
- **Favoriten** — ein gemerktes Foto wird auch in Immich zum Favoriten
- **Kirchenjahr** — auf Wunsch Motive passend zu Zeiten und Feiertagen

## Apple TV

Die Fassung für Apple TV liegt in [`tv/`](tv), mit derselben Bildauswahl, den
Übergängen und Beschriftungen.

- **Wandbild** — wechselnde Fotos im Vollbild; links und rechts zurück und weiter,
  Play/Pause hält an, ein Klick zeigt Favorit, Infos und das Album
- **Startet von selbst** — nach einer Ruhezeit oder gleich beim Öffnen. Apple TV
  lässt andere Apps nicht als Bildschirmschoner des Systems zu, deshalb geht das,
  solange Immich Wall offen ist
- **Alles durchsehen** — Fotos nach Monaten, Alben, Personen, Orte, Favoriten und
  Suche, auch Videos; alles davon lässt sich als Wandbild zeigen
- **Startbildschirm** — über der App Fotos vom selben Tag aus früheren Jahren
- **Link** — `immichwall://wandbild` öffnet das Wandbild, etwa aus Home Assistant

Ab tvOS 18. Anmelden mit API-Schlüssel oder mit E-Mail und Passwort; dann legt die
App in Immich einen eigenen Schlüssel an und behält das Passwort nicht. Der
Schlüssel liegt im Schlüsselbund von Apple TV.

## Installieren

Ab macOS 15, auf Apple- und Intel-Macs.

1. Das DMG aus dem [neuesten Release](https://github.com/Revisor01/immich-wall/releases/latest)
   laden und **Immich Wall** in den Ordner Programme ziehen.
2. Öffnen. Beim ersten Start erscheinen die Einstellungen.
3. Adresse und API-Schlüssel von Immich eintragen.

| Dienst | Was du brauchst |
|---|---|
| Immich | Einen API-Schlüssel aus den Kontoeinstellungen mit `asset.read`, `asset.view`, `asset.download`, `album.read`, `person.read` und `face.read`, für Favoriten dazu `asset.update` |

## Datenschutz

Die App spricht nur mit deinem Immich-Server. Keine Auswertung, kein Konto, kein
Dienst dazwischen. Der Schlüssel liegt in einer Datei auf deinem Mac, die nur
dein Benutzer lesen kann.
Menschen erkennt die App auf dem Mac selbst.

## Selbst bauen

Nötig ist Xcode ab Version 26.

```bash
scripts/bauen.sh installieren   # bauen und nach /Applications legen
scripts/bauen.sh dmg            # Abbild zum Weitergeben bauen
swift test
python3 scripts/texte.py        # ist alles übersetzt?
open tv/ImmichWall.xcodeproj    # die App für Apple TV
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
