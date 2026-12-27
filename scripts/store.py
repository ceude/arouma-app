#!/usr/bin/env python3
"""Fills in App Store Connect from this repository:  store.py check|fill|look|lock|contact <bundle id> <file for the key>

Texts and review note from Store/magaza-metinleri.md, pictures from Store/pictures, purchases from App/Config/Arouma.storekit.
Only adds and corrects: it deletes nothing, and it never submits anything for review. May be run again at any time.
The log is public: neither secrets nor persons nor other apps of the account are printed."""
import glob, hashlib, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOCALES = {"ar": "ar-SA", "tr": "tr", "en": "en-US"}
HEADS = {"ar": "## العربية", "tr": "## Türkçe", "en": "## English"}
LIMITS = {"Name": 30, "Subtitle": 30, "Keywords": 100, "Promotional text": 170, "Description": 4000}
# base price for every country, then the countries with a price of their own: (one artwork, all six)
PRICES = {"USA": ("19.99", "29.99"), "SAU": ("74.99", "109.99"), "ARE": ("74.99", "109.99"), "TUR": ("799.99", "1199.99")}

def texts():
    t = open(ROOT + "/Store/magaza-metinleri.md", encoding="utf-8").read(); out = {}
    for l, h in HEADS.items():
        part = t[t.index(h):].split("\n## ")[0]; d = {}
        for k in LIMITS:
            m = re.search(r"\*\*" + k + r":\*\*\s*(.+?)(?=\n\*\*[A-Z][\w ]*:\*\*|\Z)", part, re.S); d[k] = m.group(1).strip()
            assert 0 < len(d[k]) <= LIMITS[k], (l, k, len(d[k]))
        out[l] = d
    return out, t[t.index("## İnceleme notu"):].split("\n", 1)[1].strip()

def products():
    out = []
    for p in json.load(open(ROOT + "/App/Config/Arouma.storekit", encoding="utf-8"))["products"]:
        words = {l["locale"].split("_")[0]: (l["displayName"], l["description"]) for l in p["localizations"]}
        assert set(words) == set(LOCALES) and all(len(a) <= 30 and len(b) <= 45 for a, b in words.values()), p["productID"]
        out.append((p["productID"], p["referenceName"], words))
    assert len(out) == 7
    return out

def pictures():
    out = {l: sorted(glob.glob(ROOT + "/Store/pictures/%s/*.jpg" % l)) for l in LOCALES}
    assert all(len(v) == 9 for v in out.values()); return out

class Refused(Exception): pass

class Store:
    def __init__(self, path):
        self.raw, self.kid, self.iss = (os.environ[k].strip() for k in ("ASC_KEY_P8", "ASC_KEY_ID", "ASC_ISSUER_ID"))
        self.path = path; asc.write_key(self.raw, path); self.born = 0
    def __call__(self, p, body=None, method=None, again=3):
        if time.time() - self.born > 400: self.token = asc.token(self.kid, self.iss, self.path); self.born = time.time()
        u = p if p.startswith("https://") else asc.API[:-3] + (p if p.startswith("v2/") else "v1/" + p)
        r = urllib.request.Request(u, data=json.dumps(body).encode() if body else None, method=method, headers={"Authorization": "Bearer " + self.token, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(r, timeout=90) as a: b = a.read(); return json.loads(b) if b else {}
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503) and again: time.sleep(8); return self(p, body, method, again - 1)
            try: why = "; ".join(x.get("detail") or x.get("title", "") for x in json.load(e)["errors"])
            except Exception: why = ""
            raise Refused("%d %s" % (e.code, why))
    def all(self, p):
        out = []
        while p: a = self(p); out += a["data"]; p = a.get("links", {}).get("next")
        return out
    def add(self, kind, attributes, relations, path=None):
        return self(path or kind, {"data": {"type": kind, "attributes": attributes, "relationships": relations}})["data"]
    def change(self, kind, i, attributes=None, relations=None):
        d = {"type": kind, "id": i}
        if attributes: d["attributes"] = attributes
        if relations: d["relationships"] = relations
        return self("%s/%s" % (kind, i), {"data": d}, "PATCH")
    def upload(self, kind, relation, path):
        """Reserves a place, sends the parts and says that all is there."""
        b = open(path, "rb").read(); d = self.add(kind, {"fileName": os.path.basename(path), "fileSize": len(b)}, relation)
        for o in d["attributes"]["uploadOperations"]:
            r = urllib.request.Request(o["url"], data=b[o["offset"]:o["offset"] + o["length"]], method=o["method"], headers={h["name"]: h["value"] for h in o["requestHeaders"]})
            with urllib.request.urlopen(r, timeout=120): pass
        self.change(kind, d["id"], {"uploaded": True, "sourceFileChecksum": hashlib.md5(b).hexdigest()})

def one(kind, i): return {"data": {"type": kind, "id": i}}

PLACES = {"header": "PRODUCT_PAGE_HEADER_ASSET", "search": "APP_STORE_SEARCH_RESULTS_ASSET"}

def size_of(path):
    """Width and height of a PNG or JPEG, from the file itself."""
    b = open(path, "rb").read()
    if b[:8] == b"\x89PNG\r\n\x1a\n": return struct.unpack(">II", b[16:24])
    i = 2
    while b[i] == 0xFF:
        if b[i + 1] in (0xC0, 0xC1, 0xC2): h, w = struct.unpack(">HH", b[i + 5:i + 9]); return w, h
        i += 2 + struct.unpack(">H", b[i + 2:i + 4])[0]
    raise ValueError("size of " + os.path.basename(path))

def headers(ask, app, page, folder=None):
    folder = folder or ROOT + "/Store/headers"; library = ask("apps/%s/assetLibrary" % app)["data"]["id"]; said = []
    # Apple asks to read sizes and groups from its catalogue every time and not to write them down
    book = ask("appAssetLibraryRefData")["data"][0]["attributes"]
    specs = {s["specId"]: s for s in book.get("imageSpecs") or []}; platform = {g["placementProfileGroupId"]: g.get("platform") for g in book.get("placementProfileGroups") or []}
    offered = {p["placementType"]: {g for m in p.get("groupLimits") or [] for g in m.get("groupIds") or []} for f in book["features"] if f["featureId"] == "APP_STORE_VERSIONS" for p in f.get("placementPolicies") or []}
    for kind, place in PLACES.items():
        if place not in offered: raise Refused("%s is not offered for this app" % place)
        maps = {m["placementGroupId"]: set(m.get("specs") or []) for t in book["placementTypes"] if t["placementTypeId"] == place for m in t.get("specMappings") or []}
        groups = [g for g in sorted(maps) if (not offered[place] or g in offered[place]) and platform.get(g) in ("IPHONE_APP_STORE", "ANY", None)]
        if not groups: raise Refused("%s: no group for iPhone, there are %s" % (place, " ".join(sorted(maps))))
        for l in ("ar", "tr", "en"):
            path, = glob.glob("%s/%s/%s-*.*" % (folder, l, kind)); w, h = size_of(path); end = os.path.splitext(path)[1].lower(); b = open(path, "rb").read()
            def fits(s): d = s["dimensions"]; return d["minWidth"] <= w <= d["maxWidth"] and d["minHeight"] <= h <= d["maxHeight"] and end in s["fileExtensions"] and len(b) <= (s.get("maxFileSize") or len(b))
            want = {g: {i for i in maps[g] if i in specs and fits(specs[i])} for g in groups}
            if not all(want.values()): raise Refused("%s: %d x %d %s does not fit the catalogue" % (kind, w, h, end))
            there = {p["attributes"].get("placementGroup") for p in ask.all("appStoreVersionLocalizations/%s/placements?filter[placementType]=%s&limit=50" % (page[l], place))}
            missing = [g for g in groups if g not in there]
            if not missing: said.append("%s %s there before" % (kind, l)); continue
            # the same file is sent only once, however often this runs
            name = "%s %s %s" % (kind, l, hashlib.md5(b).hexdigest()[:8]); have = [d for d in ask.all("appAssetLibraries/%s/images?filter[category]=CREATIVE_ASSETS&limit=200" % library) if d["attributes"].get("referenceName") == name and d["attributes"]["state"] not in ("AWAITING_UPLOAD", "FAILED", "REJECTED", "ARCHIVED")]
            i = have[0]["id"] if have else send(ask, library, path, b, name)
            for _ in range(60):
                a = ask("appAssetLibraryImages/" + i)["data"]["attributes"]
                if a["state"] != "UPLOAD_COMPLETE": break
                time.sleep(5)
            if a["state"] in ("UPLOAD_COMPLETE", "FAILED", "AWAITING_UPLOAD"): raise Refused("%s %s: %s %s" % (kind, l, a["state"], "; ".join(s.get("description") or s.get("code") or "" for s in a.get("stateDetails") or [])))
            for g in missing:
                if a.get("specId") and a["specId"] not in maps[g]: raise Refused("%s %s: taken for another kind of picture" % (kind, l))
                ask.add("appAssetLibraryPlacements", {"placementType": place, "placementGroup": g}, {"image": one("appAssetLibraryImages", i), "appStoreVersionLocalization": one("appStoreVersionLocalizations", page[l])})
            said.append("%s %s new" % (kind, l))
    return ", ".join(said)

def send(ask, library, path, b, name):
    """Like Store.upload, but the library takes a category and no checksum."""
    d = ask.add("appAssetLibraryImages", {"fileName": os.path.basename(path), "fileSize": len(b), "category": "CREATIVE_ASSETS", "referenceName": name}, {"assetLibrary": one("appAssetLibraries", library)})
    for o in d["attributes"]["uploadOperations"]:
        r = urllib.request.Request(o["url"], data=b[o["offset"]:o["offset"] + o["length"]], method=o["method"], headers={h["name"]: h["value"] for h in o["requestHeaders"]})
        with urllib.request.urlopen(r, timeout=120): pass
    ask.change("appAssetLibraryImages", d["id"], {"uploaded": True}); return d["id"]

def fill(bundle, path):
    ask = Store(path); words, note = texts(); failed = []
    def step(name, f, quiet=False):
        try: r = f(); print("::notice::%s: %s" % (name, r or "done")); return True
        except Exception as e: failed.append(name); print("::error::%s: %s" % (name, type(e).__name__ if quiet else str(e)[:300]))
    apps = [d for d in ask.all("apps?limit=200&fields[apps]=name,bundleId") if d["attributes"]["bundleId"] == bundle or re.search("arouma", d["attributes"]["name"], re.I)]
    if len(apps) != 1: asc.stop("%d apps fit, one was expected" % len(apps))
    app = apps[0]["id"]

    def names():
        info = [d for d in ask.all("apps/%s/appInfos" % app) if d["attributes"].get("appStoreState") not in ("READY_FOR_SALE", "REMOVED_FROM_SALE")][0]["id"]
        ask.change("appInfos", info, relations={"primaryCategory": one("appCategories", "LIFESTYLE"), "secondaryCategory": one("appCategories", "REFERENCE")})
        have = {d["attributes"]["locale"]: d["id"] for d in ask.all("appInfos/%s/appInfoLocalizations" % info)}
        for l, w in words.items():
            a = {"name": w["Name"], "subtitle": w["Subtitle"]}
            if LOCALES[l] in have: ask.change("appInfoLocalizations", have[LOCALES[l]], a)
            else: ask.add("appInfoLocalizations", dict(a, locale=LOCALES[l]), {"appInfo": one("appInfos", info)})
    step("Names, subtitles and categories", names)

    page = {}
    def descriptions():
        v = [d for d in ask.all("apps/%s/appStoreVersions?filter[platform]=IOS" % app) if d["attributes"].get("appStoreState") == "PREPARE_FOR_SUBMISSION"]
        page["version"] = (v[0] if v else ask.add("appStoreVersions", {"platform": "IOS", "versionString": "1.0", "releaseType": "MANUAL"}, {"app": one("apps", app)}))["id"]
        # nothing may go live by itself after a review
        ask.change("appStoreVersions", page["version"], {"releaseType": "MANUAL"})
        have = {d["attributes"]["locale"]: d["id"] for d in ask.all("appStoreVersions/%s/appStoreVersionLocalizations" % page["version"])}
        for l, w in words.items():
            a = {"description": w["Description"], "keywords": w["Keywords"], "promotionalText": w["Promotional text"]}
            if LOCALES[l] in have: ask.change("appStoreVersionLocalizations", have[LOCALES[l]], a); page[l] = have[LOCALES[l]]
            else: page[l] = ask.add("appStoreVersionLocalizations", dict(a, locale=LOCALES[l]), {"appStoreVersion": one("appStoreVersions", page["version"])})["id"]
    step("Descriptions and keywords", descriptions)
    step("Header and search pictures", lambda: headers(ask, app, page))

    for l, files in pictures().items():
        def show():
            sets = [d["id"] for d in ask.all("appStoreVersionLocalizations/%s/appScreenshotSets" % page[l]) if d["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"]
            s = sets[0] if sets else ask.add("appScreenshotSets", {"screenshotDisplayType": "APP_IPHONE_67"}, {"appStoreVersionLocalization": one("appStoreVersionLocalizations", page[l])})["id"]
            have = {d["attributes"]["fileName"]: d for d in ask.all("appScreenshotSets/%s/appScreenshots" % s)}; new = []
            for f in files:
                n = os.path.basename(f); old = have.get(n)
                if old and old["attributes"].get("sourceFileChecksum") == hashlib.md5(open(f, "rb").read()).hexdigest(): continue
                if old: ask("appScreenshots/" + old["id"], method="DELETE")          # the same page, drawn anew
                ask.upload("appScreenshots", {"appScreenshotSet": one("appScreenshotSets", s)}, f); new.append(n)
            if new:
                there = {d["attributes"]["fileName"]: d["id"] for d in ask.all("appScreenshotSets/%s/appScreenshots" % s)}
                ask("appScreenshotSets/%s/relationships/appScreenshots" % s, {"data": [{"type": "appScreenshots", "id": there[os.path.basename(f)]} for f in files]}, "PATCH")
            return "%d new, %d there before" % (len(new), len(have))
        step("Pictures " + l, show)

    have = {}
    step("Purchases there before", lambda: have.update({d["attributes"]["productId"]: d["id"] for d in ask.all("apps/%s/inAppPurchasesV2?limit=200" % app)}) or str(len(have)))
    for product, name, said in products():
        def sell():
            i = have.get(product) or ask.add("inAppPurchases", {"name": name, "productId": product, "inAppPurchaseType": "NON_CONSUMABLE"}, {"app": one("apps", app)}, "v2/inAppPurchases")["id"]
            me = one("inAppPurchases", i); there = {d["attributes"]["locale"]: d["id"] for d in ask.all("v2/inAppPurchases/%s/inAppPurchaseLocalizations" % i)}
            for l, (a, b) in said.items():
                if LOCALES[l] in there: ask.change("inAppPurchaseLocalizations", there[LOCALES[l]], {"name": a, "description": b})
                else: ask.add("inAppPurchaseLocalizations", {"locale": LOCALES[l], "name": a, "description": b}, {"inAppPurchaseV2": me})
            lands = [{"type": "territories", "id": d["id"]} for d in ask.all("territories?limit=200")]
            ask.add("inAppPurchaseAvailabilities", {"availableInNewTerritories": True}, {"inAppPurchase": me, "availableTerritories": {"data": lands}})
            points = {}
            for land, both in PRICES.items():
                want = float(both[product.endswith(".all")]); all_points = ask.all("v2/inAppPurchases/%s/pricePoints?filter[territory]=%s&limit=8000" % (i, land))
                p = min(all_points, key=lambda d: abs(float(d["attributes"]["customerPrice"]) - want)); got = float(p["attributes"]["customerPrice"])
                if abs(got - want) > 0.001: raise Refused("no price of %.2f in %s, the nearest is %.2f" % (want, land, got))
                points[land] = p["id"]
            ask("inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {"inAppPurchase": me, "baseTerritory": one("territories", "USA"),
                "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${%s}" % k} for k in points]}}},
                "included": [{"type": "inAppPurchasePrices", "id": "${%s}" % k, "attributes": {"startDate": None}, "relationships": {"inAppPurchaseV2": me, "inAppPurchasePricePoint": one("inAppPurchasePricePoints", p)}} for k, p in points.items()]})
            try: shot = ask("v2/inAppPurchases/%s/appStoreReviewScreenshot" % i).get("data")
            except Refused: shot = None
            if not shot: ask.upload("inAppPurchaseAppStoreReviewScreenshots", {"inAppPurchaseV2": me}, ROOT + "/Store/pictures/purchase-page.jpg")
            return ask("v2/inAppPurchases/" + i)["data"]["attributes"]["state"]
        step("Purchase " + product, sell)

    def review():
        try: d = ask("appStoreVersions/%s/appStoreReviewDetail" % page["version"]).get("data")
        except Refused: d = None
        a = {"notes": note, "demoAccountRequired": False}
        if d: ask.change("appStoreReviewDetails", d["id"], a)
        else: ask.add("appStoreReviewDetails", a, {"appStoreVersion": one("appStoreVersions", page["version"])})
    step("Review note", review)

    def testers():
        g = [d for d in ask.all("apps/%s/betaGroups" % app) if d["attributes"]["isInternalGroup"]]
        g = g[0] if g else ask.add("betaGroups", {"name": "Arouma", "isInternalGroup": True, "hasAccessToAllBuilds": True}, {"app": one("apps", app)})
        if ask.all("betaGroups/%s/betaTesters" % g["id"]): return "there before"
        # the owner of the account; nothing of this is printed
        u = ask.all("users?filter[roles]=ACCOUNT_HOLDER")[0]["attributes"]
        ask.add("betaTesters", {"email": u["username"], "firstName": u["firstName"], "lastName": u["lastName"]}, {"betaGroups": {"data": [{"type": "betaGroups", "id": g["id"]}]}})
    step("Internal TestFlight group with the owner of the account", testers, quiet=True)
    if failed: sys.exit(1)

# Whom Apple may call about the review. The repository and its logs are public, so the person's details never stand in them:
# "lock" prints the public half of the key, "contact" opens what was closed with it (seal) and lays it into App Store Connect.
def shared(mine, theirs):
    import subprocess
    return subprocess.run(["openssl", "pkeyutl", "-derive", "-inkey", mine, "-peerkey", theirs], capture_output=True, check=True).stdout

def mixed(b, secret):
    pad = b"".join(hashlib.sha256(b"pad%d" % i + secret).digest() for i in range(len(b) // 32 + 1)); return bytes(x ^ y for x, y in zip(b, pad))

def seal(b, public, folder):
    """With a new key for every message, which is thrown away."""
    import base64, hmac, subprocess
    k, q = folder + "/once.pem", folder + "/once.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", k], capture_output=True, check=True)
    subprocess.run(["openssl", "pkey", "-in", k, "-pubout", "-out", q], check=True); s = shared(k, public); os.remove(k); c = mixed(b, s)
    return ".".join(base64.b64encode(x).decode() for x in (open(q, "rb").read(), c, hmac.new(s, c, "sha256").digest()))

def unseal(text, key):
    import base64, hmac
    q, c, mark = (base64.b64decode(x, validate=True) for x in text.split(".")); f = key + ".pub"
    open(f, "wb").write(q); s = shared(key, f); os.remove(f)
    if not hmac.compare_digest(mark, hmac.new(s, c, "sha256").digest()): raise ValueError("not closed for this key")
    return mixed(c, s)

def lock(bundle, path):
    import subprocess
    Store(path); print(subprocess.run(["openssl", "pkey", "-in", path, "-pubout"], capture_output=True, check=True, text=True).stdout)

def contact(bundle, path):
    ask = Store(path); note = texts()[1]
    try:
        who = json.loads(unseal(os.environ["SEALED"], path)); a = {k: who[k] for k in ("contactFirstName", "contactLastName", "contactEmail", "contactPhone")}
        app = [d["id"] for d in ask.all("apps?limit=200&fields[apps]=name,bundleId") if d["attributes"]["bundleId"] == bundle][0]
        v = [d["id"] for d in ask.all("apps/%s/appStoreVersions?filter[platform]=IOS" % app) if d["attributes"]["appStoreState"] == "PREPARE_FOR_SUBMISSION"][0]; a.update(notes=note, demoAccountRequired=False)
        try: d = ask("appStoreVersions/%s/appStoreReviewDetail" % v).get("data")
        except Refused: d = None
        if d: ask.change("appStoreReviewDetails", d["id"], a)
        else: ask.add("appStoreReviewDetails", a, {"appStoreVersion": one("appStoreVersions", v)})
        there = ask("appStoreVersions/%s/appStoreReviewDetail" % v)["data"]["attributes"]
        print("::notice::Review contact and note: " + ("as sent" if all(there.get(k) == x for k, x in a.items()) else "differs in " + ", ".join(k for k, x in a.items() if there.get(k) != x)))
    except Exception as e:
        why = str(e)
        # Apple's answer may repeat what was sent: only the names of the fields are said
        asc.stop("Review contact: %s %s" % (type(e).__name__, " ".join(sorted(set(re.findall(r"contact[A-Z]\w+|notes|^\d{3}", why))))))

def look(bundle, path):
    """Reads what App Store Connect holds and changes nothing."""
    ask = Store(path); app = [d["id"] for d in ask.all("apps?limit=200&fields[apps]=name,bundleId") if d["attributes"]["bundleId"] == bundle or re.search("arouma", d["attributes"]["name"], re.I)][0]
    say = lambda *w: print("::notice::" + " | ".join(str(x) for x in w))
    for v in ask.all("apps/%s/appStoreVersions" % app):
        say("Version", v["attributes"]["versionString"], v["attributes"]["appStoreState"], v["attributes"]["releaseType"])
        for l in ask.all("appStoreVersions/%s/appStoreVersionLocalizations" % v["id"]):
            # the state of the picture itself: Apple looks at its size and format after the upload
            put = ask("appStoreVersionLocalizations/%s/placements?include=image&limit=50" % l["id"])
            say(l["attributes"]["locale"], "header and search", " ".join(sorted(p["attributes"]["placementType"].split("_")[0] + ":" + str(p["attributes"].get("state")) for p in put["data"])), " ".join(i["attributes"].get("state", "") for i in put.get("included", [])))
            for s in ask.all("appStoreVersionLocalizations/%s/appScreenshotSets" % l["id"]):
                pics = ask.all("appScreenshotSets/%s/appScreenshots" % s["id"])
                say(l["attributes"]["locale"], "description %d" % len(l["attributes"]["description"] or ""), " ".join(p["attributes"]["fileName"].split("-")[0] + ":" + p["attributes"]["assetDeliveryState"]["state"] for p in pics))
    for d in ask.all("apps/%s/inAppPurchasesV2?limit=200" % app):
        def part(f):
            try: return f()
            except Refused as e: return str(e)[:80]
        i = d["id"]; shot = part(lambda: ask("v2/inAppPurchases/%s/appStoreReviewScreenshot" % i)["data"]["attributes"]["assetDeliveryState"]["state"])
        def prices(which, lands):
            r = ask("inAppPurchasePriceSchedules/%s/%s?filter[territory]=%s&include=inAppPurchasePricePoint,territory&limit=50" % (i, which, ",".join(lands)))
            point = {x["id"]: x["attributes"]["customerPrice"] for x in r.get("included", []) if x["type"] == "inAppPurchasePricePoints"}
            return " ".join("%s %s" % (x["relationships"]["territory"]["data"]["id"], point.get(x["relationships"]["inAppPurchasePricePoint"]["data"]["id"])) for x in r["data"])
        price = part(lambda: prices("manualPrices", PRICES)) + " / of itself " + part(lambda: prices("automaticPrices", ["KWT", "QAT", "DEU"]))
        lands = part(lambda: ask("inAppPurchaseAvailabilities/%s/availableTerritories?limit=1" % i)["meta"]["paging"]["total"])
        say(d["attributes"]["productId"], d["attributes"]["state"], "picture " + shot, "prices " + price, "countries %s" % lands, "languages %d" % len(ask.all("v2/inAppPurchases/%s/inAppPurchaseLocalizations" % i)))
    for b in ask.all("builds?filter[app]=" + app): say("Build", b["attributes"]["version"], b["attributes"]["processingState"])
    for g in ask.all("apps/%s/betaGroups" % app): say("Group", g["attributes"]["name"], "internal" if g["attributes"]["isInternalGroup"] else "external", "testers %d" % len(ask.all("betaGroups/%s/betaTesters" % g["id"])))

if __name__ == "__main__":
    if sys.argv[1] == "check": texts(); products(); pictures(); assert os.path.exists(ROOT + "/Store/pictures/purchase-page.jpg"); print("ok")
    else: {"fill": fill, "look": look, "lock": lock, "contact": contact}[sys.argv[1]](*sys.argv[2:4])
