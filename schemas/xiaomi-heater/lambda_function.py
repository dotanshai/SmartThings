# XiaomiHeaterSchema v2 - multi-user SmartThings Schema Connector for Xiaomi/Smartmi heaters (zhimi.heater.*)
import base64, hashlib, hmac, json, os, random, re, string, time, urllib.parse, urllib.request, urllib.error, http.cookiejar
from decimal import Decimal
import boto3

PROFILE_ID = os.environ["PROFILE_ID"]
CLIENT_ID = os.environ["CLIENT_ID"]
CLIENT_SECRET = os.environ["CLIENT_SECRET"]
SECRET = os.environ["SIGN_SECRET"]
TABLE = os.environ.get("TABLE", "XiaomiHeaterSession")
TABLE_REGION = os.environ.get("TABLE_REGION", "us-east-1")
SERVERS = ["sg", "de", "i2", "us", "ru", "cn"]
TMIN, TMAX = 18, 28
NS = os.environ.get("CAP_NS", "vehiclepatch55148")
IND_ON = int(os.environ.get("IND_ON", "0"))

_ddb = boto3.resource("dynamodb", region_name=TABLE_REGION).Table(TABLE)
_cache = {}

def log(*a):
    try:
        print(json.dumps(a, default=str)[:2000])
    except Exception:
        print(str(a)[:2000])

def _h(msg):
    return hmac.new(SECRET.encode(), msg.encode(), hashlib.sha256).hexdigest()

LEGACY_ACCESS = _h("access")
LEGACY_REFRESH = _h("refresh")

def _clean(o):
    if isinstance(o, Decimal):
        return int(o)
    if isinstance(o, dict):
        return {k: _clean(v) for k, v in o.items()}
    return o

# ---------------- tokens ----------------
def make_code(uid):
    ts = str(int(time.time()))
    return f"{ts}.{uid}.{_h('code' + ts + uid)}"

def code_uid(code):
    try:
        ts, uid, sig = code.split(".")
        if hmac.compare_digest(sig, _h("code" + ts + uid)) and time.time() - int(ts) < 600:
            return uid
    except Exception:
        pass
    return None

def access_for(uid):
    return f"u.{uid}.{_h('access' + uid)}"

def refresh_for(uid):
    return f"r.{uid}.{_h('refresh' + uid)}"

def token_key(tok):
    """access token -> DynamoDB session key"""
    if hmac.compare_digest(tok, LEGACY_ACCESS):
        return "main"
    try:
        p, uid, sig = tok.split(".")
        if p == "u" and hmac.compare_digest(sig, _h("access" + uid)):
            return "user#" + uid
    except Exception:
        pass
    return None

# ---------------- Xiaomi account login ----------------
class _NoRedir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None

def _js(t):
    if isinstance(t, bytes):
        t = t.decode(errors="ignore")
    return json.loads(t.replace("&&&START&&&", ""))

class XLogin:
    def __init__(self, cookies=None, dev=None, uas=None):
        self.cj = http.cookiejar.CookieJar()
        self.dev = dev or "".join(random.choice(string.ascii_lowercase) for _ in range(6))
        self.uas = uas or "".join(random.choice("ABCDEF0123456789") for _ in range(13))
        self.ua = "Android-7.1.1-1.0.0-ONEPLUS A3010-136-" + self.uas + " APP/xiaomi.smarthome APPV/62830"
        self.op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.cj))
        self.nr = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.cj), _NoRedir)
        if cookies:
            for c in cookies:
                self.ck(*c)
        else:
            for d in (".mi.com", ".xiaomi.com"):
                self.ck("sdkVersion", "accountsdk-18.8.15", d)
                self.ck("deviceId", self.dev, d)

    def ck(self, name, val, domain, path="/"):
        self.cj.set_cookie(http.cookiejar.Cookie(0, name, val, None, False, domain, True, domain.startswith("."), path, True,
                                                 False, None, False, None, None, {}))

    def ckv(self, name):
        return next((c.value for c in self.cj if c.name == name), "")

    def dump(self):
        return [[c.name, c.value, c.domain, c.path] for c in self.cj]

    def raw(self, url, data=None, follow=True):
        r = urllib.request.Request(url, data=data, headers={"User-Agent": self.ua, "Content-Type": "application/x-www-form-urlencoded"})
        try:
            resp = (self.op if follow else self.nr).open(r, timeout=15)
        except urllib.error.HTTPError as e:
            resp = e
        return resp.headers, resp.read()

URL1 = "https://account.xiaomi.com/pass/serviceLogin?sid=xiaomiio&_json=true"
URL2 = "https://account.xiaomi.com/pass/serviceLoginAuth2?"

def login_start(user, pw):
    L = XLogin()
    L.ck("userId", user, ".account.xiaomi.com")
    _, b = L.raw(URL1)
    s1 = _js(b)
    fields = {"sid": "xiaomiio", "hash": hashlib.md5(pw.encode()).hexdigest().upper(),
              "callback": "https://sts.api.io.mi.com/sts", "qs": "%3Fsid%3Dxiaomiio%26_json%3Dtrue",
              "user": user, "_sign": s1.get("_sign", ""), "_json": "true"}
    return login_auth2(L, fields)

def login_auth2(L, fields):
    _, b = L.raw(URL2 + urllib.parse.urlencode(fields), data=b"")
    s2 = _js(b)
    if s2.get("captchaUrl"):
        cu = s2["captchaUrl"]
        cu = cu if cu.startswith("http") else "https://account.xiaomi.com" + cu
        _, img = L.raw(cu)
        return "captcha", L, {"fields": fields}, base64.b64encode(img).decode()
    if s2.get("notificationUrl"):
        return login_2fa_start(L, s2["notificationUrl"])
    if s2.get("ssecurity"):
        return login_finish(L, s2["ssecurity"], s2["location"], str(s2.get("userId") or ""))
    return "error", L, {}, str(s2.get("desc") or s2.get("description") or "Login failed - check user and password")

def login_2fa_start(L, nurl):
    L.raw(nurl)
    ctx = urllib.parse.parse_qs(urllib.parse.urlparse(nurl).query)["context"][0]
    base = {"sid": "xiaomiio", "context": ctx, "_locale": "en_US"}
    _, b = L.raw("https://account.xiaomi.com/identity/list?" + urllib.parse.urlencode(base))
    try:
        lst = _js(b)
    except Exception:
        lst = {}
    opts = lst.get("options") or [lst.get("flag", 8)]
    flag = 8 if 8 in opts else 4
    kind = "Email" if flag == 8 else "Phone"
    q = dict(base, _dc=str(int(time.time() * 1000)), mask="0")
    L.raw(f"https://account.xiaomi.com/identity/auth/send{kind}Ticket?" + urllib.parse.urlencode(q),
          data=urllib.parse.urlencode({"retry": "0", "icode": "", "_json": "true", "ick": L.ckv("ick")}).encode())
    return "2fa", L, {"ctx": ctx, "flag": flag, "kind": kind}, kind.lower()

def login_2fa_verify(L, d, code):
    base = {"sid": "xiaomiio", "context": d["ctx"], "_locale": "en_US"}
    flag, kind = d["flag"], d["kind"]
    q = dict(base, _flag=str(flag), _json="true", mask="0")
    h, b = L.raw(f"https://account.xiaomi.com/identity/auth/verify{kind}?" + urllib.parse.urlencode(q),
                 data=urllib.parse.urlencode({"_flag": str(flag), "ticket": code, "trust": "true", "_json": "true", "ick": L.ckv("ick")}).encode(),
                 follow=False)
    b = b.decode(errors="ignore")
    nxt = None
    try:
        nxt = _js(b).get("location")
    except Exception:
        pass
    nxt = nxt or h.get("Location")
    if not nxt:
        m = re.search(r"https://account\.xiaomi\.com/identity/result/check[^\"'\s<]*", b)
        nxt = m.group(0) if m else None
    if not nxt:
        return "2fa", L, d, "wrong code, try again"
    for _ in range(8):
        h, b = L.raw(nxt, follow=False)
        b = b.decode(errors="ignore")
        ep = h.get("extension-pragma")
        if ep:
            try:
                ss = json.loads(ep).get("ssecurity")
            except Exception:
                ss = None
            if ss:
                loc = h.get("Location")
                if not loc:
                    m = re.search(r"https://sts\.api\.io\.mi\.com/sts[^\"'\s<]*", b)
                    loc = m.group(0) if m else None
                return login_finish(L, ss, loc, "")
        loc = h.get("Location")
        if not loc:
            if "Tips" in b:
                continue
            break
        nxt = urllib.parse.urljoin(nxt, loc)
    return "error", L, {}, "Verification failed, please start again"

def login_finish(L, ssecurity, location, uid):
    L.raw(location)
    st = L.ckv("serviceToken")
    uid = uid or L.ckv("userId")
    if not st or not uid:
        return "error", L, {}, "Login failed (no service token)"
    sess = {"id": "user#" + uid, "uid": uid, "ssecurity": ssecurity, "serviceToken": st, "passToken": L.ckv("passToken"),
            "deviceId": L.dev, "uaSuffix": L.uas, "server": "sg", "savedAt": int(time.time())}
    found = 0
    for srv in SERVERS:
        sess["server"] = srv
        try:
            found = len(heaters(sess, False))
        except Exception as e:
            log("probe", srv, repr(e))
            found = 0
        if found:
            break
    if not found:
        sess["server"] = "sg"
    _ddb.put_item(Item=sess)
    _cache[sess["id"]] = sess
    log("login ok", uid, sess["server"], found)
    return "ok", L, sess, found

def renew(sess):
    """get a fresh serviceToken using the stored passToken (no password / 2FA)"""
    L = XLogin(dev=sess.get("deviceId"), uas=sess.get("uaSuffix"))
    for d in (".mi.com", ".xiaomi.com"):
        L.ck("sdkVersion", "accountsdk-18.8.15", d)
        L.ck("deviceId", L.dev, d)
    L.ck("userId", sess["uid"], ".account.xiaomi.com")
    L.ck("passToken", sess.get("passToken", ""), ".account.xiaomi.com")
    _, b = L.raw(URL1)
    s1 = _js(b)
    if not (s1.get("ssecurity") and s1.get("location")):
        raise Exception("session expired - relink needed")
    L.raw(s1["location"])
    st = L.ckv("serviceToken")
    if not st:
        raise Exception("renew: no serviceToken")
    sess.update({"ssecurity": s1["ssecurity"], "serviceToken": st, "passToken": L.ckv("passToken") or sess.get("passToken", ""),
                 "savedAt": int(time.time())})
    _ddb.put_item(Item=sess)
    log("renewed", sess["id"])
    return sess

# ---------------- MIoT cloud API ----------------
def rc4(key, data):
    S = list(range(256)); j = 0
    for i in range(256):
        j = (j + S[i] + key[i % len(key)]) % 256; S[i], S[j] = S[j], S[i]
    i = j = 0; out = bytearray()
    for b in bytes(1024) + data:
        i = (i + 1) % 256; j = (j + S[i]) % 256; S[i], S[j] = S[j], S[i]
        out.append(b ^ S[(S[i] + S[j]) % 256])
    return bytes(out[1024:])

def _sig(method, path, sn, params):
    parts = [method, path] + [f"{k}={v}" for k, v in params.items()] + [sn]
    return base64.b64encode(hashlib.sha1("&".join(parts).encode()).digest()).decode()

def _api(s, path, data):
    server = s.get("server", "sg")
    host = "https://api.io.mi.com/app" if server == "cn" else f"https://{server}.api.io.mi.com/app"
    ua = "Android-7.1.1-1.0.0-ONEPLUS A3010-136-" + s.get("uaSuffix", "0123456789ABC") + " APP/xiaomi.smarthome APPV/62830"
    nonce = base64.b64encode(os.urandom(8) + int(time.time() * 1000 / 60000).to_bytes(4, "big")).decode()
    sn = base64.b64encode(hashlib.sha256(base64.b64decode(s["ssecurity"]) + base64.b64decode(nonce)).digest()).decode()
    key = base64.b64decode(sn)
    p = {"data": json.dumps(data)}
    p["rc4_hash__"] = _sig("POST", path, sn, p)
    p = {k: base64.b64encode(rc4(key, v.encode())).decode() for k, v in p.items()}
    p.update({"signature": _sig("POST", path, sn, p), "ssecurity": s["ssecurity"], "_nonce": nonce})
    cookie = (f"userId={s['uid']}; yetAnotherServiceToken={s['serviceToken']}; serviceToken={s['serviceToken']}; "
              "locale=en_GB; timezone=GMT+02:00; channel=MI_APP_STORE")
    r = urllib.request.Request(host + path + "?" + urllib.parse.urlencode(p), data=b"", headers={
        "User-Agent": ua, "Accept-Encoding": "identity", "Content-Type": "application/x-www-form-urlencoded",
        "x-xiaomi-protocal-flag-cli": "PROTOCAL-HTTP2", "MIOT-ENCRYPT-ALGORITHM": "ENCRYPT-RC4", "Cookie": cookie})
    with urllib.request.urlopen(r, timeout=12) as resp:
        return json.loads(rc4(key, base64.b64decode(resp.read())).decode())

def api(s, path, data):
    try:
        return _api(s, path, data)
    except Exception as e:
        log("api fail, renewing", s.get("id"), repr(e))
        renew(s)
        return _api(s, path, data)

def session(key):
    if key not in _cache:
        it = _ddb.get_item(Key={"id": key}).get("Item")
        if not it:
            raise Exception("no session for " + key)
        _cache[key] = _clean(it)
    return _cache[key]

def heaters(s, safe=True):
    res = (api if safe else _api)(s, "/home/device_list", {"getVirtualModel": False, "getHuamiDevices": 0})
    devs = (res.get("result") or {}).get("list") or []
    return [d for d in devs if str(d.get("model", "")).startswith("zhimi.heater")]

def read_states(s, dids):
    params = []
    for did in dids:
        params += [{"did": did, "siid": 2, "piid": 1}, {"did": did, "siid": 2, "piid": 5}, {"did": did, "siid": 4, "piid": 7},
                   {"did": did, "siid": 3, "piid": 1}, {"did": did, "siid": 5, "piid": 1}, {"did": did, "siid": 6, "piid": 1}, {"did": did, "siid": 7, "piid": 3}]
    r = api(s, "/miotspec/prop/get", {"params": params})
    out = {did: {"online": False} for did in dids}
    for x in r.get("result") or []:
        d = out.setdefault(str(x.get("did")), {"online": False})
        if x.get("code") == 0:
            d["online"] = True
            d[(x["siid"], x["piid"])] = x.get("value")
    return out

def set_props(s, did, props):
    r = api(s, "/miotspec/prop/set", {"params": [{"did": did, "siid": a, "piid": b, "value": v} for (a, b), v in props.items()]})
    log("set", did, {str(k): v for k, v in props.items()}, r.get("result"))
    return r

# ---------------- ST Schema ----------------
def st_states(st):
    if not st.get("online"):
        return []
    on = bool(st.get((2, 1)))
    cur, tgt = st.get((4, 7)), st.get((2, 5))
    heating = on and (cur is None or tgt is None or float(cur) < float(tgt))
    states = [
        {"component": "main", "capability": "st.switch", "attribute": "switch", "value": "on" if on else "off"},
        {"component": "main", "capability": "st.thermostatMode", "attribute": "thermostatMode", "value": "heat" if heating else "off"},
        {"component": "main", "capability": "st.thermostatMode", "attribute": "supportedThermostatModes", "value": ["off", "heat"]},
        {"component": "main", "capability": "st.thermostatHeatingSetpoint", "attribute": "heatingSetpointRange",
         "value": {"minimum": TMIN, "maximum": TMAX, "step": 1}, "unit": "C"},
    ]
    for cap, key in ((NS + ".heaterChildLock", (5, 1)), (NS + ".heaterSound", (6, 1)), (NS + ".heaterIndicator", (7, 3))):
        v = st.get(key)
        if v is not None:
            if key == (7, 3):
                v = int(v) == IND_ON
            states.append({"component": "main", "capability": cap, "attribute": "state", "value": "on" if v else "off"})
    if st.get((3, 1)) is not None:
        states.append({"component": "main", "capability": NS + ".heaterTimer", "attribute": "hours", "value": int(st[(3, 1)])})
    if st.get((2, 5)) is not None:
        states.append({"component": "main", "capability": "st.thermostatHeatingSetpoint", "attribute": "heatingSetpoint", "value": st[(2, 5)], "unit": "C"})
    if st.get((4, 7)) is not None:
        states.append({"component": "main", "capability": "st.temperatureMeasurement", "attribute": "temperature", "value": st[(4, 7)], "unit": "C"})
    return states

def ds(did, st):
    d = {"externalDeviceId": did, "deviceCookie": {}, "states": st_states(st)}
    if not st.get("online"):
        d["deviceError"] = [{"errorEnum": "DEVICE-UNAVAILABLE", "detail": "heater offline"}]
    return d

# ---------------- callbacks (push to SmartThings) ----------------
ST_CLIENT_ID = os.environ.get("ST_CLIENT_ID", "")
ST_CLIENT_SECRET = os.environ.get("ST_CLIENT_SECRET", "")

def _post_json(url, body, timeout=15):
    r = urllib.request.Request(url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json", "Accept": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=timeout) as resp:
            t = resp.read().decode()
            return resp.status, (json.loads(t) if t else {})
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="ignore")[:500]

def _cb_token_request(s, grant):
    urls = json.loads(s["cb_urls"])
    auth = {"grantType": grant, "clientId": ST_CLIENT_ID, "clientSecret": ST_CLIENT_SECRET}
    if grant == "authorization_code":
        auth["code"] = s["cb_code"]
    else:
        auth["refreshToken"] = s["cb_refresh"]
    st, res = _post_json(urls["oauthToken"], {"headers": {"schema": "st-schema", "version": "1.0", "interactionType":
                         "accessTokenRequest" if grant == "authorization_code" else "refreshAccessTokens", "requestId": os.urandom(8).hex()},
                         "callbackAuthentication": auth})
    ca = res.get("callbackAuthentication") if isinstance(res, dict) else None
    if not ca or not ca.get("accessToken"):
        raise Exception(f"callback token {grant} failed: {st} {res}")
    s.update({"cb_access": ca["accessToken"], "cb_refresh": ca.get("refreshToken", s.get("cb_refresh", "")),
              "cb_expires": int(time.time()) + int(ca.get("expiresIn", 86400)) - 300})
    s.pop("cb_code", None)
    _ddb.put_item(Item=s)
    log("callback token ok", s.get("id"), grant)

def cb_token(s):
    if not s.get("cb_access") or int(s.get("cb_expires", 0)) < time.time():
        _cb_token_request(s, "refresh_token")
    return s["cb_access"]

def grant_callback(s, req):
    ca = req.get("callbackAuthentication") or {}
    s["cb_code"] = ca.get("code", "")
    s["cb_urls"] = json.dumps(req.get("callbackUrls") or {})
    _cb_token_request(s, "authorization_code")

def rediscover(s):
    devs = [{"externalDeviceId": str(d["did"]), "deviceUniqueId": str(d["did"]), "friendlyName": d.get("name") or "Xiaomi Heater",
             "manufacturerInfo": {"manufacturerName": "Xiaomi", "modelName": d.get("model")},
             "deviceHandlerType": PROFILE_ID} for d in heaters(s)]
    url = json.loads(s["cb_urls"])["stateCallback"]
    body = {"headers": {"schema": "st-schema", "version": "1.0", "interactionType": "discoveryCallback", "requestId": os.urandom(8).hex()},
            "authentication": {"tokenType": "Bearer", "token": cb_token(s)}, "devices": devs}
    return _post_json(url, body)

def sync_one(s):
    hs = heaters(s)
    if not hs:
        return "no heaters"
    dids = [str(d["did"]) for d in hs]
    sts = read_states(s, dids)
    body = {"headers": {"schema": "st-schema", "version": "1.0", "interactionType": "stateCallback", "requestId": os.urandom(8).hex()},
            "authentication": {"tokenType": "Bearer", "token": cb_token(s)},
            "deviceState": [ds(did, sts.get(did, {})) for did in dids]}
    return _post_json(json.loads(s["cb_urls"])["stateCallback"], body)

def admin(event):
    if not hmac.compare_digest(str(event.get("secret", "")), SECRET):
        return {"error": "forbidden"}
    keys = [event["key"]] if event.get("key") else [it["id"] for it in _ddb.scan(ProjectionExpression="id").get("Items", [])
                                                    if it["id"] == "main" or it["id"].startswith("user#")]
    def work(k):
        try:
            _cache.pop(k, None)
            s = session(k)
            if not s.get("cb_urls"):
                return k, "no callback access (relink needed once)"
            if event.get("admin") == "rediscover":
                return k, rediscover(s)
            if event.get("admin") == "sync":
                return k, sync_one(s)
            return k, "unknown admin command"
        except Exception as e:
            return k, "error: " + repr(e)
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(max_workers=8) as ex:
        out = dict(ex.map(work, keys))
    log("admin", event.get("admin"), out)
    return out

def hdr(req, itype):
    return {"schema": "st-schema", "version": "1.0", "interactionType": itype, "requestId": (req.get("headers") or {}).get("requestId", "")}

def schema(req):
    itype = (req.get("headers") or {}).get("interactionType", "")
    log("schema", itype)
    if itype in ("integrationDeleted", "interactionResult"):
        if itype == "interactionResult":
            log("interactionResult", req)
        return {"headers": hdr(req, itype)}
    key = token_key((req.get("authentication") or {}).get("token", ""))
    if not key:
        return {"headers": hdr(req, "interactionResult"), "globalError": {"errorEnum": "TOKEN-EXPIRED", "detail": "invalid token"}}
    s = session(key)
    if itype == "discoveryRequest":
        devs = [{"externalDeviceId": str(d["did"]), "deviceUniqueId": str(d["did"]), "friendlyName": d.get("name") or "Xiaomi Heater",
                 "manufacturerInfo": {"manufacturerName": "Xiaomi", "modelName": d.get("model")},
                 "deviceHandlerType": PROFILE_ID} for d in heaters(s)]
        return {"headers": hdr(req, "discoveryResponse"), "requestGrantCallbackAccess": True, "devices": devs}
    if itype == "stateRefreshRequest":
        dids = [d["externalDeviceId"] for d in req.get("devices") or []] or [str(d["did"]) for d in heaters(s)]
        sts = read_states(s, dids)
        return {"headers": hdr(req, "stateRefreshResponse"), "deviceState": [ds(did, sts.get(did, {})) for did in dids]}
    if itype == "commandRequest":
        out = []
        for dev in req.get("devices") or []:
            did = dev["externalDeviceId"]
            props = {}
            for c in dev.get("commands") or []:
                cap, cmd, args = c.get("capability"), c.get("command"), c.get("arguments") or []
                if cap == "st.switch":
                    props[(2, 1)] = cmd == "on"
                elif cap == "st.thermostatMode":
                    mode = args[0] if cmd == "setThermostatMode" and args else cmd
                    props[(2, 1)] = mode != "off"
                elif cap == NS + ".heaterChildLock" and args:
                    props[(5, 1)] = args[0] == "on"
                elif cap == NS + ".heaterSound" and args:
                    props[(6, 1)] = args[0] == "on"
                elif cap == NS + ".heaterIndicator" and args:
                    props[(7, 3)] = IND_ON if args[0] == "on" else (1 - IND_ON)
                elif cap == NS + ".heaterTimer" and args:
                    props[(3, 1)] = max(0, min(12, int(float(args[0]))))
                elif cap == "st.thermostatHeatingSetpoint" and args:
                    props[(2, 5)] = max(TMIN, min(TMAX, int(round(float(args[0])))))
            if props:
                set_props(s, did, props)
            st = read_states(s, [did]).get(did, {})
            if st.get("online"):
                st.update(props)
            out.append(ds(did, st))
        return {"headers": hdr(req, "commandResponse"), "deviceState": out}
    if itype == "grantCallbackAccess":
        grant_callback(s, req)
        return {"headers": hdr(req, "grantCallbackAccess")}
    return {"headers": hdr(req, "interactionResult"), "globalError": {"errorEnum": "INVALID-INTERACTION-TYPE", "detail": itype}}

# ---------------- OAuth pages (Lambda Function URL) ----------------
def http_resp(code, body="", ctype="text/html; charset=utf-8", headers=None):
    h = {"Content-Type": ctype}
    h.update(headers or {})
    return {"statusCode": code, "headers": h, "body": body}

def esc(s):
    return str(s).replace("&", "&amp;").replace('"', "&quot;").replace("<", "&lt;")

CSS = ("body{font-family:sans-serif;max-width:420px;margin:30px auto;padding:0 16px;color:#222}"
       "input,button{font-size:18px;padding:10px;width:100%;box-sizing:border-box;margin-top:10px}"
       "button{background:#1bc98a;color:#fff;border:0;border-radius:6px}.e{color:#c00}.n{font-size:13px;color:#666}")

def page(inner, msg=""):
    m = f'<p class="e">{esc(msg)}</p>' if msg else ""
    return http_resp(200, f'<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">'
                          f'<title>Xiaomi Heater</title><style>{CSS}</style></head><body>'
                          f'<img src="icon.png" width="64" height="64"><h2>Xiaomi Heater for SmartThings</h2>{m}{inner}</body></html>')

def login_form(ru, state, msg=""):
    return page(f'''<p>Log in with your <b>Xiaomi Home (Mi Home)</b> account.<br>&#1492;&#1514;&#1495;&#1489;&#1512;&#1493; &#1506;&#1501; &#1495;&#1513;&#1489;&#1493;&#1503; &#1492;-Xiaomi Home &#1513;&#1500;&#1499;&#1501;.</p>
<form method="post"><input name="user" placeholder="Mi ID / email / phone" autocomplete="username">
<input name="pw" type="password" placeholder="Password" autocomplete="current-password">
<input type="hidden" name="redirect_uri" value="{esc(ru)}"><input type="hidden" name="state" value="{esc(state)}">
<button type="submit">Log in</button></form>
<p class="n">Your password is used once to log in to Xiaomi and is not stored.<br>&#1492;&#1505;&#1497;&#1505;&#1502;&#1492; &#1502;&#1513;&#1502;&#1513;&#1514; &#1512;&#1511; &#1500;&#1492;&#1514;&#1495;&#1489;&#1512;&#1493;&#1514; &#1493;&#1488;&#1497;&#1504;&#1492; &#1504;&#1513;&#1502;&#1512;&#1514;.</p>''', msg)

def save_pending(L, step, data, ru, state):
    pid = "pending#" + os.urandom(12).hex()
    _ddb.put_item(Item={"id": pid, "step": step, "data": json.dumps(data), "cookies": json.dumps(L.dump()),
                        "dev": L.dev, "uas": L.uas, "ru": ru, "state": state, "ttl": int(time.time()) + 900})
    return pid

def load_pending(pid):
    it = _ddb.get_item(Key={"id": pid}).get("Item") if pid.startswith("pending#") else None
    if not it or int(it.get("ttl", 0)) < time.time():
        return None
    L = XLogin(cookies=json.loads(it["cookies"]), dev=it["dev"], uas=it["uas"])
    return it, L, json.loads(it["data"])

def render_result(res, ru, state):
    kind, L, data, extra = res
    if kind == "ok":
        if not extra:
            return login_form(ru, state, "Logged in, but no Xiaomi heater was found in this account.")
        sep = "&" if "?" in ru else "?"
        return http_resp(302, "", headers={"Location": ru + sep + urllib.parse.urlencode({"code": make_code(data["uid"]), "state": state})})
    if kind == "captcha":
        pid = save_pending(L, "captcha", data, ru, state)
        return page(f'''<p>Type the characters in the image:</p><img src="data:image/jpeg;base64,{extra}" style="width:100%">
<form method="post"><input name="captcha" autocomplete="off" autofocus><input type="hidden" name="login_id" value="{pid}">
<button type="submit">Continue</button></form>''')
    if kind == "2fa":
        pid = save_pending(L, "2fa", data, ru, state)
        msg = extra if extra.startswith("wrong") else ""
        how = data.get("kind", "Email").lower()
        return page(f'''<p>Xiaomi sent a verification code to your {how}. Enter it here:<br>&#1513;&#1500;&#1495;&#1504;&#1493; &#1511;&#1493;&#1491; &#1488;&#1497;&#1502;&#1493;&#1514; - &#1492;&#1494;&#1497;&#1504;&#1493; &#1488;&#1493;&#1514;&#1493; &#1499;&#1488;&#1503;:</p>
<form method="post"><input name="code" inputmode="numeric" autocomplete="one-time-code" autofocus><input type="hidden" name="login_id" value="{pid}">
<button type="submit">Verify</button></form>''', msg)
    return login_form(ru, state, extra)

def oauth(event):
    path = event.get("rawPath", "/")
    method = event["requestContext"]["http"]["method"]
    body = event.get("body") or ""
    if event.get("isBase64Encoded"):
        body = base64.b64decode(body).decode()
    form = dict(urllib.parse.parse_qsl(body)) if body else {}
    qs = event.get("queryStringParameters") or {}
    if path.endswith("/icon.png"):
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "icon.png"), "rb") as fh:
            return {"statusCode": 200, "headers": {"Content-Type": "image/png", "Cache-Control": "max-age=86400"},
                    "body": base64.b64encode(fh.read()).decode(), "isBase64Encoded": True}
    if path.endswith("/authorize"):
        if method == "GET":
            return login_form(qs.get("redirect_uri", ""), qs.get("state", ""))
        try:
            if form.get("login_id"):
                p = load_pending(form["login_id"])
                if not p:
                    return page("<p>Session expired. Please close this window and link again.</p>")
                it, L, data = p
                ru, state = it["ru"], it["state"]
                if it["step"] == "captcha":
                    data["fields"]["captCode"] = form.get("captcha", "").strip()
                    return render_result(login_auth2(L, data["fields"]), ru, state)
                return render_result(login_2fa_verify(L, data, form.get("code", "").strip()), ru, state)
            ru, state = form.get("redirect_uri", ""), form.get("state", "")
            if not (urllib.parse.urlparse(ru).hostname or "").endswith("smartthings.com"):
                return http_resp(400, "bad redirect_uri", "text/plain")
            if not form.get("user") or not form.get("pw"):
                return login_form(ru, state, "Enter user and password")
            return render_result(login_start(form["user"].strip(), form["pw"]), ru, state)
        except Exception as e:
            log("authorize ERROR", repr(e))
            return page("<p>Something went wrong. Please close this window and try again.</p>")
    if path.endswith("/token") and method == "POST":
        cid, csec = form.get("client_id", ""), form.get("client_secret", "")
        auth = (event.get("headers") or {}).get("authorization", "")
        if auth.lower().startswith("basic "):
            cid, _, csec = base64.b64decode(auth[6:]).decode().partition(":")
        if cid != CLIENT_ID or not hmac.compare_digest(csec, CLIENT_SECRET):
            return http_resp(401, json.dumps({"error": "invalid_client"}), "application/json")
        gt = form.get("grant_type")
        uid = None
        if gt == "authorization_code":
            uid = code_uid(form.get("code", ""))
        elif gt == "refresh_token":
            rt = form.get("refresh_token", "")
            if hmac.compare_digest(rt, LEGACY_REFRESH):
                return http_resp(200, json.dumps({"access_token": LEGACY_ACCESS, "refresh_token": LEGACY_REFRESH,
                                                  "token_type": "Bearer", "expires_in": 315360000}), "application/json")
            try:
                p, u, sig = rt.split(".")
                if p == "r" and hmac.compare_digest(sig, _h("refresh" + u)):
                    uid = u
            except Exception:
                pass
        if not uid:
            return http_resp(400, json.dumps({"error": "invalid_grant"}), "application/json")
        return http_resp(200, json.dumps({"access_token": access_for(uid), "refresh_token": refresh_for(uid),
                                          "token_type": "Bearer", "expires_in": 315360000}), "application/json")
    return http_resp(404, "not found", "text/plain")

def lambda_handler(event, context):
    try:
        if "requestContext" in event and "http" in event.get("requestContext", {}):
            return oauth(event)
        if event.get("source") == "aws.events" and any("rule/XiaomiHeaterSync" in r for r in event.get("resources") or []):
            return admin({"admin": "sync", "secret": SECRET})
        if "admin" in event:
            return admin(event)
        return schema(event)
    except Exception as e:
        log("ERROR", repr(e))
        if "requestContext" in event:
            return http_resp(500, "error", "text/plain")
        return {"headers": hdr(event, "interactionResult"), "globalError": {"errorEnum": "BAD-REQUEST", "detail": str(e)[:200]}}