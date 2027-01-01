"""Nachgebauter Immich-Server für die Prüfungen. Aufruf: server.py <Port> [Ordner mit JPEG-Dateien]"""
import hashlib, json, struct, sys, urllib.parse, zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PORT = int(sys.argv[1])
FOTOS = sorted(Path(sys.argv[2]).glob("*.jpg")) if len(sys.argv) > 2 else []
VIDEO = next(iter(Path(sys.argv[2]).glob("*.mp4")), None) if len(sys.argv) > 2 else None
ORTE = [("Büsum", "Germany"), ("Heide", "Germany"), ("Bergen", "Norway"), ("Lissabon", "Portugal"), ("Husum", "Germany")]
ALBEN = ["Sommer an der See", "Wandern im Harz", "Familientreffen", "Winterspaziergang", "Hafentage", "Garten", "Kurzurlaub", "Herbstlicht"]
PERSONEN = ["Anna Beispiel", "Bernd Muster", "Clara Probe", "David Beispiel", "Emma Muster", "Finn Probe", "Greta Beispiel"]


def kennung(art, n):
    h = hashlib.md5(f"{art}{n}".encode()).hexdigest()
    return f"{h[:8]}-{h[8:12]}-4{h[13:16]}-a{h[17:20]}-{h[20:32]}"


def bauen():
    alle = []
    for n in range(420):
        jahr, monat, tag = 2026 - n // 60, 12 - (n // 5) % 12, 28 - (n % 5) * 5
        # Ein Teil fällt auf den heutigen Tag, sonst gäbe es keine Jahrestage.
        if n % 60 == 59:
            import datetime
            h = datetime.date.today()
            jahr, monat, tag = h.year - 1 - n // 60, h.month, min(h.day, 28)
        hoch = n % 5 == 2
        alle.append({"id": kennung("foto", n), "n": n, "type": "VIDEO" if n % 23 == 7 else "IMAGE", "isFavorite": n % 9 == 0, "width": 1500 if hoch else 2400, "height": 2000 if hoch else 1600,
                     "duration": 9500 if n % 23 == 7 else None, "originalFileName": f"IMG_{1000 + n}.JPG", "localDateTime": f"{jahr}-{monat:02}-{tag:02}T14:32:00.000Z", "ort": ORTE[n % 5], "album": n % 8, "person": n % 7})
    return sorted(alle, key=lambda a: a["localDateTime"], reverse=True)


ALLE = bauen()
NACH = {a["id"]: a for a in ALLE}


def flaeche(n, b=480, h=320):
    """Verlauf als PNG, wenn keine Fotos da sind."""
    o, u = [(60 + n * 47) % 200 + 40, (20 + n * 91) % 200 + 40, (120 + n * 29) % 200 + 40], [(200 - n * 31) % 200, (90 + n * 57) % 200, (30 + n * 83) % 200]
    zeilen = b"".join(b"\0" + bytes(int(o[i] + (u[i] - o[i]) * y / h) for i in range(3)) * b for y in range(h))
    teil = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + teil(b"IHDR", struct.pack(">IIBBBBB", b, h, 8, 2, 0, 0, 0)) + teil(b"IDAT", zlib.compress(zeilen)) + teil(b"IEND", b"")


def bild(a):
    if FOTOS:
        hoch = a["height"] > a["width"]
        passend = [f for f in FOTOS if f.stem.startswith("hoch") == hoch] or FOTOS
        return passend[a["n"] % len(passend)].read_bytes()
    return flaeche(a["n"], *((480, 640) if a["height"] > a["width"] else (480, 320)))


def voll(a):
    return {k: a[k] for k in ("id", "type", "isFavorite", "width", "height", "duration", "originalFileName", "localDateTime")} | {
        "exifInfo": {"city": a["ort"][0], "country": a["ort"][1], "make": "Canon", "model": "Canon EOS R6", "fNumber": 2.8, "focalLength": 35, "iso": 100, "exposureTime": "1/250", "fileSizeInByte": 4200000, "description": ""}}


def album(i):
    drin = [a for a in ALLE if a["album"] == i]
    return {"id": kennung("album", i), "albumName": ALBEN[i], "assetCount": len(drin), "albumThumbnailAssetId": drin[0]["id"], "endDate": drin[0]["localDateTime"]}


def gefiltert(f):
    def passt(a):
        return not ((f.get("type") and a["type"] != f["type"]) or (f.get("isFavorite") and not a["isFavorite"]) or (f.get("city") and a["ort"][0] != f["city"])
                    or (f.get("takenAfter") and a["localDateTime"] < f["takenAfter"]) or (f.get("takenBefore") and a["localDateTime"] > f["takenBefore"])
                    or (f.get("albumIds") and kennung("album", a["album"]) not in f["albumIds"]) or (f.get("personIds") and kennung("person", a["person"]) not in f["personIds"]))
    return [a for a in ALLE if passt(a)]


class Antwort(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def senden(self, d, art="application/json", status=200):
        if not isinstance(d, bytes):
            d = json.dumps(d).encode()
        bereich = self.headers.get("Range")
        self.send_response(206 if bereich and status == 200 else status)
        if bereich and status == 200:
            a, _, b = bereich.removeprefix("bytes=").partition("-")
            a, b, n = int(a), int(b) if b else len(d) - 1, len(d)
            b = min(b, n - 1)
            d = d[a:b + 1]
            self.send_header("Content-Range", f"bytes {a}-{b}/{n}")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Type", art)
        self.send_header("Content-Length", str(len(d)))
        self.end_headers()
        self.wfile.write(d)

    def beantworten(self):
        u = urllib.parse.urlparse(self.path)
        f = {k: v[0] for k, v in urllib.parse.parse_qs(u.query).items()}
        teile = u.path.removeprefix("/api/").split("/")
        n = int(self.headers.get("Content-Length") or 0)
        k = json.loads(self.rfile.read(n) or b"{}") if n else {}
        if teile[:2] == ["auth", "login"]:
            return self.senden({"accessToken": "sitzung"}, status=201) if k.get("password") == "richtig" else self.senden({"message": "Incorrect email or password"}, status=401)
        if self.headers.get("Authorization") == "Bearer sitzung":
            return self.senden({"secret": "probe"} if teile[0] == "api-keys" else {}, status=201)
        if self.headers.get("x-api-key") != "probe":
            return self.senden({"message": "Invalid API key"}, status=401)
        match teile:
            case ["timeline", "buckets"]:
                monate = {}
                for a in self.bestand(f):
                    monate[a["localDateTime"][:7] + "-01"] = monate.get(a["localDateTime"][:7] + "-01", 0) + 1
                self.senden([{"timeBucket": m, "count": c} for m, c in monate.items()])
            case ["timeline", "bucket"]:
                l = [a for a in self.bestand(f) if a["localDateTime"][:7] == f["timeBucket"][:7]]
                self.senden({"id": [a["id"] for a in l], "isFavorite": [a["isFavorite"] for a in l], "isImage": [a["type"] == "IMAGE" for a in l], "ratio": [a["width"] / a["height"] for a in l],
                             "duration": [a["duration"] for a in l], "city": [a["ort"][0] for a in l], "fileCreatedAt": [a["localDateTime"] for a in l], "localOffsetHours": [0 for _ in l]})
            case ["search", "random"]:
                import random
                l = gefiltert(k)
                self.senden([voll(a) for a in random.sample(l, min(len(l), k.get("size", 250)))])
            case ["search", "smart" | "metadata"]:
                l = [] if k.get("query", "").lower() == "nichts" else gefiltert(k)
                s, g = k.get("page", 1), k.get("size", 100)
                self.senden({"assets": {"items": [voll(a) for a in l[(s - 1) * g:s * g]], "nextPage": str(s + 1) if len(l) > s * g else None}})
            case ["search", "cities"]:
                self.senden([voll(next(a for a in ALLE if a["ort"] == o)) for o in ORTE])
            case ["albums"]:
                self.senden([album(NACH[f["assetId"]]["album"])] if "assetId" in f else [album(i) for i in range(len(ALBEN))])
            case ["people"]:
                self.senden({"people": [{"id": kennung("person", i), "name": p} for i, p in enumerate(PERSONEN)], "hasNextPage": False})
            case ["people", p, "thumbnail"]:
                i = next(i for i in range(len(PERSONEN)) if kennung("person", i) == p)
                self.senden(bild(ALLE[i * 3]), "image/jpeg")
            case ["faces"]:
                self.senden([])
            case ["assets", "video"] if VIDEO:
                self.senden({})
            case ["assets", i] if i in NACH:
                if "isFavorite" in k:
                    NACH[i]["isFavorite"] = k["isFavorite"]
                self.senden(voll(NACH[i]) | {"people": [{"name": PERSONEN[NACH[i]["person"]]}]})
            case ["assets", i, "thumbnail"] if i in NACH:
                self.senden(bild(NACH[i]), "image/jpeg")
            case ["assets", i, "video", "playback"] if VIDEO:
                self.senden(VIDEO.read_bytes(), "video/mp4")
            case _:
                self.senden({"message": "Not found"}, status=404)

    def bestand(self, f):
        return [a for a in ALLE if not ((f.get("isFavorite") and not a["isFavorite"]) or (f.get("albumId") and kennung("album", a["album"]) != f["albumId"]) or (f.get("personId") and kennung("person", a["person"]) != f["personId"]))]

    do_GET = do_POST = do_PUT = beantworten


ThreadingHTTPServer(("127.0.0.1", PORT), Antwort).serve_forever()
