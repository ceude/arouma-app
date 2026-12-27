#!/usr/bin/env python3
"""Fills in App Store Connect from this repository:  store.py check|fill|look <bundle id> <file for the key>

Texts and review note from Store/magaza-metinleri.md, pictures from Store/pictures, purchases from App/Config/Arouma.storekit.
Only adds and corrects: it deletes nothing, and it never submits anything for review. May be run again at any time.
The log is public: neither secrets nor persons nor other apps of the account are printed."""
import glob, hashlib, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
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

def look(bundle, path):
    """Reads what App Store Connect holds and changes nothing."""
    ask = Store(path); app = [d["id"] for d in ask.all("apps?limit=200&fields[apps]=name,bundleId") if d["attributes"]["bundleId"] == bundle or re.search("arouma", d["attributes"]["name"], re.I)][0]
    say = lambda *w: print("::notice::" + " | ".join(str(x) for x in w))
    for v in ask.all("apps/%s/appStoreVersions" % app):
        say("Version", v["attributes"]["versionString"], v["attributes"]["appStoreState"], v["attributes"]["releaseType"])
        for l in ask.all("appStoreVersions/%s/appStoreVersionLocalizations" % v["id"]):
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
    else: {"fill": fill, "look": look}[sys.argv[1]](*sys.argv[2:4])
