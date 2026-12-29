# -*- coding: utf-8 -*-
"""500 平均欧赔（全场独赢：主胜/和局/客胜）采集
一页覆盖 100 场，每轮只发 1 个请求，极低干扰。
"""
import re, os, json, time, random, gzip, datetime
from urllib.request import Request, urlopen

BASE = "https://odds.500.com"
HERE = os.path.dirname(os.path.abspath(__file__))
SNAP = os.path.join(HERE, "snapshot_ou.json")
LOG = os.path.join(HERE, "feed_ou.log")
TOPIC = "https://ntfy.mzte.de/odds_k7x2m9q4bj"
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
CYCLE = 100

def log(msg):
    line = "%s %s" % (datetime.datetime.now().strftime("%m-%d %H:%M:%S"), msg)
    print(line, flush=True)
    try:
        open(LOG, "a", encoding="utf-8").write(line + "\n")
    except Exception:
        pass

def fetch(url):
    req = Request(url, headers={
        "User-Agent": UA,
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.8",
        "Referer": BASE + "/",
        "Connection": "keep-alive",
    })
    r = urlopen(req, timeout=25)
    raw = r.read()
    if r.headers.get("Content-Encoding") == "gzip":
        raw = gzip.decompress(raw)
    return raw.decode("gb18030", errors="ignore")

TAG = re.compile(r'<[^>]+>')
TD  = re.compile(r'<td[^>]*>(.*?)</td>', re.S)

def clean(s):
    return re.sub(r'\s+', ' ', TAG.sub("", s).replace("&nbsp;", " ")).strip()

def parse(html):
    """按日期块切分，返回 [{dt, lg, h, a, w, d, l, rr}]"""
    # 日期块位置
    marks = [(m.start(), m.group(1)) for m in re.finditer(r'(\d{4}-\d{2}-\d{2})\(星期', html)]
    out = []
    rows = [(m.start(), m.group(1)) for m in re.finditer(r'<tr class="tr\d"[^>]*id="tb_(\d+)"[^>]*>', html)]
    for pos, fid in rows:
        d = None
        for mp, md in marks:
            if mp < pos:
                d = md
        end = html.find("</tr>", pos)
        seg = html[pos:end if end > 0 else pos + 3000]
        tds = [clean(t) for t in TD.findall(seg)]
        vals = [x for x in tds if x]
        if len(vals) < 7:
            continue
        # 0 时间 1 联赛 2 主队 3 客队 4 主胜 5 平 6 客胜 7 返还率
        def num(s):
            m = re.search(r'\d+\.\d+', s)
            return float(m.group(0)) if m else None
        w, dr, l = num(vals[4]), num(vals[5]), num(vals[6])
        if not (w and dr and l):
            continue
        rr = num(vals[7]) if len(vals) > 7 else None
        out.append({"fid": fid, "dt": (d or "") + " " + vals[0], "lg": vals[1],
                    "h": vals[2], "a": vals[3], "w": w, "d": dr, "l": l, "rr": rr})
    return out

def build_chunks(items, ts=None):
    ts = ts or int(time.time())
    arr = [[m["lg"], m["h"], m["a"], m["dt"][5:16], m["w"], m["d"], m["l"],
            (round(m["rr"], 1) if m["rr"] else None)] for m in items]
    chunks, cur, ln = [], [], 0
    for it in arr:
        b = len(json.dumps(it, ensure_ascii=False, separators=(",", ":")).encode())
        if cur and ln + b > 3300:
            chunks.append(cur); cur, ln = [], 0
        cur.append(it); ln += b
    if cur:
        chunks.append(cur)
    return [{"src": "ou", "ts": ts, "pg": i, "pc": len(chunks), "total": len(arr), "m": ch}
            for i, ch in enumerate(chunks)]

def push(payload):
    data = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode()
    req = Request(TOPIC, data=data, headers={"Content-Type": "application/json", "User-Agent": "odds/1.0"})
    last = None
    for i in range(3):
        try:
            return urlopen(req, timeout=90).status
        except Exception as e:
            last = "ERR:%s" % e
            time.sleep(2.5 + 2 * i)
    return last

def cycle():
    html = fetch(BASE + "/ouzhi.php")
    items = parse(html)
    if not items:
        log("解析为空")
        return
    items.sort(key=lambda m: m["dt"])
    snap = {"ts": int(time.time()), "items": items}
    json.dump(snap, open(SNAP, "w", encoding="utf-8"), ensure_ascii=False)
    chunks = build_chunks(items)
    res = []
    for c in chunks:
        res.append(push(c))
        time.sleep(1.0)
    log("场次 %d, 片 %d, 推送 %s" % (len(items), len(chunks), res))

def main():
    log("feed_ou 启动")
    while True:
        try:
            cycle()
        except Exception as e:
            log("异常 %s" % e)
        time.sleep(CYCLE + random.uniform(0, 20))

if __name__ == "__main__":
    main()
