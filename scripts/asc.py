#!/usr/bin/env python3
"""App Store Connect, before an upload:  asc.py ready|team <bundle id> <file for the key>

ready  checks the three secrets, registers the bundle id if it is new and looks whether the app has been created
team   the same, and writes the team to $GITHUB_ENV, hidden from the log
Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8. Only the standard library and openssl. Never prints any of the secrets."""
import base64, json, os, re, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

API = "https://api.appstoreconnect.apple.com/v1/"

def stop(m): print("::error::" + m); sys.exit(1)
def b64(b): return base64.urlsafe_b64encode(b).rstrip(b"=").decode()

def write_key(raw, path):
    """Rebuilds the key file from whatever survived pasting."""
    body = re.sub(r"[^A-Za-z0-9+/=]", "", re.sub(r"-+\s*(BEGIN|END)[A-Z ]*-*", "", raw.replace("\\n", "\n")))
    if len(body) < 150: stop("ASC_KEY_P8 is too short: %d key characters, about 200 expected. Paste the whole .p8 file" % len(body))
    try: der = base64.b64decode(body, validate=True)
    except Exception: stop("ASC_KEY_P8 is not a .p8 key")
    b = base64.b64encode(der).decode()
    with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        f.write("-----BEGIN PRIVATE KEY-----\n" + "\n".join(b[i:i + 64] for i in range(0, len(b), 64)) + "\n-----END PRIVATE KEY-----\n")
    if subprocess.run(["openssl", "pkey", "-in", path, "-noout"], capture_output=True).returncode: stop("ASC_KEY_P8 is incomplete or damaged")

def raw_signature(der):
    """r and s, 32 bytes each, out of the DER that openssl writes."""
    out, i = b"", 2
    for _ in range(2):
        n = der[i + 1]; out += der[i + 2:i + 2 + n].lstrip(b"\0").rjust(32, b"\0"); i += 2 + n
    return out

def token(kid, iss, path):
    now = int(time.time())
    t = b64(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode()) + "." + b64(json.dumps({"iss": iss, "iat": now - 30, "exp": now + 600, "aud": "appstoreconnect-v1"}).encode())
    return t + "." + b64(raw_signature(subprocess.run(["openssl", "dgst", "-sha256", "-sign", path], input=t.encode(), capture_output=True, check=True).stdout))

def main(what, bundle, path):
    raw, kid, iss = (os.environ.get(k, "").strip() for k in ("ASC_KEY_P8", "ASC_KEY_ID", "ASC_ISSUER_ID"))
    lacking = [k for k, v in (("ASC_KEY_ID", kid), ("ASC_ISSUER_ID", iss), ("ASC_KEY_P8", raw)) if not v]
    if lacking: stop("Missing in Settings > Secrets and variables > Actions: " + ", ".join(lacking))
    if not re.fullmatch(r"[A-Z0-9]{8,14}", kid): stop("ASC_KEY_ID does not look like a Key ID (about 10 capital letters and digits)")
    if not re.fullmatch(r"[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", iss): stop("ASC_ISSUER_ID does not look like an Issuer ID (8-4-4-4-12 characters with dashes)")
    write_key(raw, path); t = token(kid, iss, path)

    def ask(p, body=None):
        r = urllib.request.Request(API + p, data=json.dumps(body).encode() if body else None, headers={"Authorization": "Bearer " + t, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(r, timeout=60) as a: return json.load(a)
        except urllib.error.HTTPError as e:
            try: why = "; ".join(x.get("title", "") for x in json.load(e)["errors"])
            except Exception: why = ""
            stop("App Store Connect answered %d to %s: %s" % (e.code, p.split("?")[0], why))

    def ids(): return [d["attributes"] for d in ask("bundleIds?" + urllib.parse.urlencode({"filter[identifier]": bundle, "limit": 200}))["data"] if d["attributes"]["identifier"] == bundle]
    mine = ids()
    if not mine:
        ask("bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": bundle, "name": "Arouma", "platform": "IOS"}}}); mine = ids()
        print("::notice::Registered the bundle id " + bundle)
    apps = [d for d in ask("apps?" + urllib.parse.urlencode({"filter[bundleId]": bundle}))["data"] if d["attributes"]["bundleId"] == bundle]
    if not apps:
        # the log is public: only an app that bears this name is spoken of, never the others of the account
        every = [d["attributes"] for d in ask("apps?limit=200&fields[apps]=name,bundleId,primaryLocale")["data"]]
        for x in every:
            if re.search("arouma|\u0623\u0631\u0648\u0645", x["name"] + x["bundleId"], re.I): stop("The app exists with another bundle id: %s | %s | %s" % (x["name"], x["bundleId"], x["primaryLocale"]))
    if not apps: stop("The key works. Now create the app once by hand: App Store Connect > Apps > + > New App, bundle id " + bundle)
    print("::notice::The key works and the app exists")
    if what == "team":
        team = mine[0]["seedId"]; print("::add-mask::" + team)
        with open(os.environ["GITHUB_ENV"], "a") as f: f.write("TEAM=%s\n" % team)

if __name__ == "__main__": main(*sys.argv[1:4])
