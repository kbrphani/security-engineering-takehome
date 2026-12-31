"""Optional offline projection. Never emit source rows, tokens or IP addresses."""
from collections import Counter, deque
from datetime import datetime
from ipaddress import ip_address, ip_network
import json
from pathlib import Path
import re
import sys

zone = Path(__file__).with_name("zone.tf").read_text()
limits = list(map(int, re.findall(r"requests_per_period\s*= (?:local.auth_tuned \? )?(\d+)", zone)))
assert limits == [60, 12] and re.findall(r"\bperiod\s*= (?:local.auth_tuned \? )?(\d+)", zone) == ["10", "10"]
rule = next(line for line in zone.splitlines() if "auth/login" in line and "ip.src in" in line)
blocks = [ip_network(x) for x in re.search(r"ip.src in \{([^}]+)", rule)[1].split()]
voucher_ip = re.search(r"ip.src eq ([0-9.]+)", rule)[1]
assert 'lower(http.user_agent) contains' in zone and 'jndi:' in zone
rows = [json.loads(line) for line in Path(sys.argv[1]).read_text().splitlines() if line]
api = [r for r in rows if r["host"] == "api.learnapp.example"]
login = [r for r in api if r["path"] == "/api/v1/auth/login"]
wave = [r for r in login if r["clientASN"] == 64501]
school = [r for r in login if r["clientIP"] == "203.0.113.150"]
checks = [r for r in api if r["path"] == "/api/v2/vouchers/check"]
search = [r for r in api if r["path"] == "/api/v1/search" and "jndi:" in r["userAgent"].lower()]
media = [r for r in api if r["path"] == "/api/v1/media/download" and r["userAgent"].startswith("okhttp/")]
assert {ip_address(r["clientIP"]) for r in wave} == {ip for net in blocks for ip in net}
assert {r["clientIP"] for r in checks} == {voucher_ip}
assert not any(ip_address(r["clientIP"]) in net for net in blocks for r in school)
assert set(Counter(r["clientIP"] for r in wave).values()) == {15}
assert list(map(len, (wave, checks, search, school, media))) == [900, 640, 36, 44, 85]

def peak(group):
    windows = {}
    highest = 0
    for row in sorted(group, key=lambda r: datetime.fromisoformat(r["ts"])):
        t = datetime.fromisoformat(row["ts"])
        window = windows.setdefault(row["clientIP"], deque())
        while window and (t - window[0]).total_seconds() >= 10:
            window.popleft()
        window.append(t)
        highest = max(highest, len(window))
    return highest

for name, group, limit in [("login wave", wave, limits[0]), ("voucher", checks, limits[1]),
                           ("shared login", school, limits[0])]:
    maximum = peak(group)
    assert maximum < limit
    print(name, len(group), "peak per IP in 10s", maximum, "limit", limit)
print("Search header matches", len(search), "Android samples", len(media))
