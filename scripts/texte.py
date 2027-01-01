"""Prüft, ob jeder Text der Oberfläche übersetzt ist. Aufruf: texte.py [--liste] [--unsplash | --tv]; --tv prüft die App für Apple TV"""
import glob, json, plistlib, re, subprocess, sys, tempfile
from pathlib import Path

wurzel = Path(__file__).resolve().parent.parent
privat = "--unsplash" in sys.argv
tv = "--tv" in sys.argv
sdk = subprocess.run(["xcrun", "--sdk", "appletvos" if tv else "macosx", "--show-sdk-path"], capture_output=True, text=True, check=True).stdout.strip()
with tempfile.TemporaryDirectory() as t:
    grund = ["xcrun", "swiftc", "-sdk", sdk, "-target", "arm64-apple-tvos18.0" if tv else "arm64-apple-macosx15.0", "-swift-version", "6", "-parse-as-library", "-wmo", "-c", "-I", t, "-emit-localized-strings", *(["-DUNSPLASH"] if privat else [])]
    for modul, ordner in (("ImmichWallKern", "Sources/ImmichWallKern"), *((("ImmichWallTV", "tv/App"), ("TopShelf", "tv/TopShelf")) if tv else (("ImmichWall", "Sources/ImmichWall"),))):
        quellen = sorted(glob.glob(str(wurzel / ordner / "*.swift")))
        subprocess.run([*grund, "-module-name", modul, "-emit-module", "-emit-module-path", f"{t}/{modul}.swiftmodule", "-emit-localized-strings-path", f"{t}/{modul}", "-o", f"{t}/{modul}.o", *quellen], check=True, capture_output=True)
    texte = {e["key"] for f in glob.glob(f"{t}/*/*.stringsdata") for tab in json.load(open(f)).get("tables", {}).values() for e in tab}
# Erst zur Laufzeit nachgeschlagen: Sprache.wort.
kirche = (wurzel / "Sources/ImmichWallKern/Kirchenjahr.swift").read_text()
texte |= set(re.findall(r'"([^"\\]+)"', kirche))
texte |= {"Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember", "Album", "Datum", "Tag", "Monat", "Jahr", "Ort", "Nordsee", "Nebel"}
texte = {x for x in texte if re.search(r"[A-Za-zÄÖÜäöü]{2}", re.sub(r"%\w+", "", x))}
if "--liste" in sys.argv:
    print("\n".join(sorted(texte)))
    sys.exit()
def lesen(name):
    return plistlib.loads(subprocess.run(["plutil", "-convert", "xml1", "-o", "-", str(wurzel / name)], capture_output=True, check=True).stdout)
mac = lesen("Resources/en.lproj/Localizable.strings")
da = lesen("tv/Texte/en.lproj/Localizable.strings") if tv else dict(mac)
if privat:
    da |= lesen("Resources/unsplash-en.strings")
platz = lambda x: sorted(re.sub(r"\d\$", "", p) for p in re.findall(r"%(?:\d\$)?(?:lld|@)", x))
fehlt, zuviel, falsch = sorted(texte - set(da)), sorted(set(da) - texte), sorted(k for k, v in da.items() if platz(k) != platz(v))
# Die private Fassung ersetzt einzelne Texte, dort bleibt aus der gemeinsamen Datei etwas übrig.
if privat:
    zuviel = [x for x in zuviel if x in lesen("Resources/unsplash-en.strings")]
anders, deutsch = [], []
if tv:
    # Gleicher Text, gleiche Übersetzung wie am Mac; die deutsche Datei wiederholt nur die Schlüssel.
    anders = sorted(k for k in set(da) & set(mac) if da[k] != mac[k])
    de = lesen("tv/Texte/de.lproj/Localizable.strings")
    deutsch = sorted(k for k in set(da) | set(de) if de.get(k) != k or k not in da)
for titel, liste in (("Nicht übersetzt", fehlt), ("Nicht mehr benutzt", zuviel), ("Platzhalter passen nicht", falsch), ("Anders als am Mac", anders), ("Deutsche Datei weicht ab", deutsch)):
    for x in liste:
        print(f"{titel}: {x}")
print(f"{len(da)} Texte übersetzt")
sys.exit(bool(fehlt or zuviel or falsch or anders or deutsch))
