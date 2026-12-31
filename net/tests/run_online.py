#!/usr/bin/env python3
"""Plays whole online sessions with several copies of the game on this computer.

Everything stays local: a small stand-in for the introduction service, one for the address server, and a relay that
adds delay, jitter, loss and outages. Usage: python3 net/tests/run_online.py [name of one test]
"""
import collections, concurrent.futures, heapq, http.server, json, os, pathlib, random, shutil, socket, struct, subprocess, sys
import tempfile, threading, time, traceback

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCREEN = ["--headless"]      # what the copies are drawn on


class Mailbox:
    """The parts of ntfy the game uses."""
    def __init__(self):
        self.topics = collections.defaultdict(list)
        self.lock = threading.Condition()
        box = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"
            def log_message(self, *a): pass
            def do_POST(self):
                body = self.rfile.read(int(self.headers["Content-Length"])).decode()
                with box.lock:
                    n = sum(len(v) for v in box.topics.values()) + 1
                    box.topics[self.path.strip("/")].append({"id": f"m{n}", "event": "message", "message": body})
                    box.lock.notify_all()
                self.send_response(200); self.send_header("Content-Length", "2"); self.end_headers()
                self.wfile.write(b"{}")
            def do_GET(self):
                path, _, query = self.path.partition("?")
                topic = path.strip("/").split("/")[0]
                since = query.partition("since=")[2]
                self.send_response(200); self.send_header("Transfer-Encoding", "chunked"); self.end_headers()
                def line(obj):
                    data = (json.dumps(obj) + "\n").encode()
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(data), data)); self.wfile.flush()
                messages = box.topics[topic]
                at = len(messages)
                if since[-1:] in ("h", "m") and since[:-1].isdigit(): at = 0
                for i, m in enumerate(messages):
                    if m["id"] == since: at = i + 1
                try:
                    line({"event": "open", "id": "o"})
                    while True:
                        with box.lock:
                            if at >= len(messages): box.lock.wait(5)
                            new = messages[at:]
                        at += len(new)
                        for m in new: line(m)
                        if not new: line({"event": "keepalive", "id": "k"})
                except OSError: pass
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.daemon_threads = True
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server.server_port}"


class Stun:
    def __init__(self):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.sock.bind(("127.0.0.1", 0))
        self.address = "127.0.0.1:%d" % self.sock.getsockname()[1]
        threading.Thread(target=self.run, daemon=True).start()
    def run(self):
        while True:
            try: data, who = self.sock.recvfrom(2000)
            except OSError: return  # closed, to be opened elsewhere
            if len(data) < 20 or data[:2] != b"\0\1": continue
            ip = struct.unpack("!I", socket.inet_aton(who[0]))[0] ^ 0x2112A442
            attr = struct.pack("!HHBBHI", 0x20, 8, 0, 1, who[1] ^ 0x2112, ip)
            self.sock.sendto(b"\1\1" + struct.pack("!H", len(attr)) + data[4:20] + attr, who)


class Relay:
    """Sits between a player and the host and spoils the connection."""
    def __init__(self, target, delay=0.0, jitter=0.0, loss=0.0):
        self.target, self.delay, self.jitter, self.loss, self.cut = target, delay, jitter, loss, False
        self.front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); self.front.bind(("127.0.0.1", 0))
        self.port = self.front.getsockname()[1]
        self.backs, self.heap, self.cv, self.n, self.bytes = {}, [], threading.Condition(), 0, 0
        threading.Thread(target=self.up, daemon=True).start()
        threading.Thread(target=self.out, daemon=True).start()
    def later(self, sock, data, to):
        self.bytes += len(data)
        if self.cut or random.random() < self.loss: return
        with self.cv:
            self.n += 1
            heapq.heappush(self.heap, (time.time() + self.delay + random.random() * self.jitter, self.n, sock, data, to))
            self.cv.notify()
    def up(self):
        while True:
            data, who = self.front.recvfrom(65536)
            if who not in self.backs:
                back = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); back.bind(("127.0.0.1", 0))
                self.backs[who] = back
                threading.Thread(target=self.down, args=(back, who), daemon=True).start()
            self.later(self.backs[who], data, self.target)
    def down(self, back, who):
        while True:
            try: data, _ = back.recvfrom(65536)
            except OSError: continue
            self.later(self.front, data, who)
    def out(self):
        while True:
            with self.cv:
                while not self.heap or self.heap[0][0] > time.time():
                    self.cv.wait(max(0.0, self.heap[0][0] - time.time()) if self.heap else None)
                _, _, sock, data, to = heapq.heappop(self.heap)
            try: sock.sendto(data, to)
            except OSError: pass


class Player:
    def __init__(self, session, name, extra=(), called=""):
        plays_as, name = name, called or name   # called: a second copy of the game on somebody's computer
        self.dir, self.name, self.n = session.dir, name, 0
        self.log = open(self.dir / f"{name}.log", "w")
        self.proc = subprocess.Popen(["godot"] + SCREEN + [ "--path", str(ROOT)] + ([] if "--fixed-fps" in SCREEN else ["--max-fps", "60"]) + ["--script",
            "res://net/tests/peer.gd", "--", f"--dir={self.dir}", f"--name={name}", f"--player-id={plays_as}", f"--player-name={plays_as}",
            f"--introducer={session.box.url}", f"--stun={session.stun.address}"] + list(extra), stdout=self.log, stderr=self.log,
            env={**os.environ, "XDG_DATA_HOME": str(self.dir / ("home_" + name))})  # saves and settings of their own
        self.wait(lambda m: m.get("up"))
    def said(self):
        path = self.dir / f"{self.name}.out"
        return [json.loads(l) for l in path.read_text().splitlines() if l.endswith("}")] if path.exists() else []
    def wait(self, test, limit=40, start=0):
        end = time.time() + limit
        while time.time() < end:
            for m in self.said()[start:]:
                if test(m): return m
            assert self.proc.poll() is None, f"{self.name} stopped"
            time.sleep(0.05)
        raise AssertionError(f"{self.name}: nothing after {limit}s; last heard {self.said()[-4:]}")
    def mark(self): return len(self.said())
    def order(self, **what):
        with open(self.dir / f"{self.name}.in", "a") as f: f.write(json.dumps(what) + "\n")
    def call(self, method, *args): self.order(do="call", method=method, args=list(args))
    def report(self):
        self.n += 1
        self.order(do="report", id=self.n)
        return self.wait(lambda m: m.get("report") == self.n)
    def until(self, test, limit=20):
        end = time.time() + limit
        while time.time() < end:
            r = self.report()
            if test(r): return r
            time.sleep(0.2)
        raise AssertionError(f"{self.name}: never happened; {json.dumps(r)[:1500]}")
    def state(self, wanted, limit=40, start=0): return self.wait(lambda m: m.get("state") == wanted, limit, start)


class Session:
    def __init__(self):
        self.dir = pathlib.Path(tempfile.mkdtemp(prefix="decathlon_net_"))
        self.box, self.stun, self.players = Mailbox(), Stun(), []
    def player(self, name):
        p = Player(self, name); self.players.append(p); return p
    def host(self):
        h = self.player("Ann"); h.call("host_session", {})
        self.code = h.wait(lambda m: m.get("state") == "lobby")["code"]
        self.port = h.report()["port"]
        return h
    def close(self):
        errors = []
        for p in self.players:
            p.proc.kill(); p.proc.wait()
            text = (self.dir / f"{p.name}.log").read_text()
            errors += [f"{p.name}: {l}" for l in text.splitlines() if "ERROR" in l and "still in use at exit" not in l]
        return errors


def seat(report, name): return next((s for s in report["roster"] if s["name"].startswith(name)), None)


def seat(report, name): return next((s for s in report["roster"] if s["name"].startswith(name)), None)


FRIENDS = ["Bob", "Cat", "Dan", "Eve", "Fay", "Gus", "Hal"]


def gather(s, count, **bad):
    """A host and friends in the lobby. The friends come through one relay that spoils the connection."""
    h = s.host()
    s.relay = Relay(("127.0.0.1", s.port), **bad)
    friends = [s.player(n) for n in FRIENDS[:count - 1]]
    for p in friends: p.call("join_session", f"{s.code}@127.0.0.1:{s.relay.port}"); p.state("lobby")
    h.until(lambda r: len(r["roster"]) == count)
    return [h] + friends


def begin(players, **options):
    h = players[0]
    h.call("start_contest", {"rivals": 0, "seed": 3, "events": ["100m", "long_jump"], **options})
    marks = [p.mark() for p in players]
    h.call("start_event")
    for p, m in zip(players, marks): p.state("in_event", 40, m)
    return marks


def same_results(players, marks, limit=60):
    lists = [p.wait(lambda m: "result" in m, limit, m)["list"] for p, m in zip(players, marks)]
    assert all(x == lists[0] for x in lists), lists
    contests = [p.report()["contest"] for p in players]
    for c in contests:
        for player in c["players"]: player.pop("kind")
        c["done"] = {k: v for k, v in c["done"].items()}
    assert all(c == contests[0] for c in contests), contests
    return {r["id"]: r for r in lists[0]}


def crash(s, p):
    p.proc.kill(); p.proc.wait()
    for end in ("out", "in"): (s.dir / f"{p.name}.{end}").unlink(missing_ok=True)


def test_code_only(s):
    """Friends find each other with nothing but the code. Wrong codes are refused, and nothing readable goes through the service."""
    h = s.host()
    time.sleep(1)
    a, b = s.player("Bob"), s.player("Cat")
    for p in (a, b):
        p.call("join_session", s.code.lower()); p.state("lobby")
    r = h.until(lambda r: len(r["roster"]) == 3)
    assert sorted(x["id"] for x in r["roster"]) == [1, 2, 3] and len({x["lane"] for x in r["roster"]}) == 3, r["roster"]
    a.call("set_ready", True); a.order(do="setting", key="multiplayer/country", value="NOR"); a.call("set_profile", {"look": "tall", "id": 9}); h.call("set_options", {"rivals": 5})
    b.until(lambda r: seat(r, "Bob")["ready"] and seat(r, "Bob")["country"] == "NOR" and seat(r, "Bob")["profile"] == {"country": "NOR", "level": "beginner", "look": "tall"} and r["options"].get("rivals") == 5)
    h.call("start_contest", {"rivals": 1, "seed": 3})
    b.until(lambda r: r["contest"] and next(p for p in r["contest"]["players"] if p["name"] == "Bob")["country"] == "NOR")
    b.call("leave_session"); h.until(lambda r: len(r["roster"]) == 2)
    b.until(lambda r: r["state"] == "offline")
    b.call("join_session", "ABCDE-ABCDE")
    assert "Nobody" in b.wait(lambda m: "Nobody" in m.get("failed", ""), 40)["failed"]
    b.call("join_session", f"ABCDE-ABCDE@127.0.0.1:{s.port}")
    b.wait(lambda m: "answered" in m.get("failed", ""))
    text = json.dumps(s.box.topics)
    assert s.code.replace("-", "") not in text and "127.0" not in text and str(s.port) not in text
    h.call("leave_session")
    assert "closed the game" in a.wait(lambda m: "failed" in m)["failed"]
    a.call("join_session", s.code)
    assert "has closed" in a.wait(lambda m: "That game" in m.get("failed", ""))["failed"]


def test_ask_first(s):
    """The host lets newcomers in one by one, can turn them away, can shut the door, and can send somebody off."""
    h = s.host()
    h.order(do="setting", key="multiplayer/join_policy", value="ask")
    h.order(do="answers", names={"Bob": True, "Cat": False})
    time.sleep(1)
    a, b, c = s.player("Bob"), s.player("Cat"), s.player("Dan")
    a.call("join_session", s.code); b.call("join_session", s.code)
    a.state("lobby")
    assert "let you in" in b.wait(lambda m: "failed" in m)["failed"]
    assert [x["name"] for x in h.report()["roster"]] == ["Ann", "Bob"]
    h.order(do="setting", key="multiplayer/join_policy", value="closed")
    time.sleep(.3)
    c.call("join_session", s.code)
    assert "closed" in c.wait(lambda m: "failed" in m)["failed"]
    h.call("remove_player", 2)
    assert "removed you" in a.wait(lambda m: "failed" in m)["failed"]
    a.call("join_session", f"{s.code}@127.0.0.1:{s.port}")
    a.wait(lambda m: "removed you from this game" in m.get("failed", ""))


def test_race(s):
    """Three players race over a poor link: one gun for all, each with their own time, and one list on every computer."""
    players = gather(s, 3, delay=0.06, jitter=0.05, loss=0.08)
    h, a, b = players
    for p, skill in zip(players, (0.5, 0.95, 0.7)): p.order(do="play", skill=skill)
    marks = begin(players, rivals=6)
    done = same_results(players, marks)
    assert len(done) == 9 and all(r["status"] == "ok" for r in done.values()), done
    assert done[2]["mark"] < done[3]["mark"] < done[1]["mark"], done
    ends = lambda r: sorted(i for n, i in r["moments"] if n == "finish" and i < 100)
    r = [p.until(lambda r: len(ends(r)) >= 3) for p in players]
    time.sleep(1); r = [p.report() for p in players]
    assert all(ends(x) == [1, 2, 3] for x in r), [ends(x) for x in r]
    guns = [x["gun"] for x in r]
    assert max(guns) - min(guns) < 0.05, f"the gun went {1000 * (max(guns) - min(guns)):.0f} ms apart"
    # Where Bob is on Ann's screen, against where Bob really is at that moment.
    errors = []
    for i, x in enumerate(r):
        for j, y in enumerate(r):
            if i == j: continue
            true, seen = r[j]["watched"][str(x_id(r[j]))], x["watched"][str(x_id(r[j]))]
            for t, d in seen:
                near = min(true, key=lambda q: abs(q[0] - t))
                if 1.0 < t < 9.0 and abs(near[0] - t) < 0.06: errors.append(abs(d - (near[1] + 9.0 * (t - near[0]))))
    errors.sort(); typical, worst = errors[len(errors) // 2], errors[int(len(errors) * 0.98)]
    assert typical < 0.5 and worst < 1.5, (typical, worst)
    print(f"    others are drawn within {typical:.2f} m typically, {worst:.2f} m at worst")
    print(f"    guns within {1000 * (max(guns) - min(guns)):.0f} ms over a poor link; marks {[done[i]['mark'] for i in (1, 2, 3)]}")


def x_id(report): return report["id"]


def test_real_events(s):
    """Every event there is, played by three over a poor link, one after another as a contest."""
    game = (ROOT / "core/game.gd").read_text()
    order = ["100m", "long_jump", "shot_put", "high_jump", "400m", "110m_hurdles", "discus", "pole_vault", "javelin", "1500m"]
    events = [e for e in order if (ROOT / game.split(f'"{e}": "res://')[1].split('"')[0]).exists()]
    if os.environ.get("EVENTS"): events = os.environ["EVENTS"].split(",")   # to share them between several runs
    players = gather(s, 3, delay=0.05, jitter=0.04, loss=0.05)
    # LEVELS=beginner,easy,hard: played as well as can be, so that the host's checks meet the best marks of each level.
    levels = os.environ.get("LEVELS", "").split(",") if os.environ.get("LEVELS") else []
    for p in players: p.order(do="play", fake=False, **({"skill": 1.0} if levels else {}))
    for p, level in zip(players, levels): p.order(do="setting", key="gameplay/level", value=level)
    if levels: players[0].until(lambda r: [x["level"] for x in r["roster"]] == levels)
    players[0].call("start_contest", {"rivals": 5, "seed": 3, "events": events})
    wrong = []
    for e in events:
        marks = [p.mark() for p in players]; players[0].call("start_event")
        done = same_results(players, marks, 400)
        mine = {i: (done[i]["mark"], done[i]["status"]) for i in (1, 2, 3)}
        print(f"    {e}: {mine}", flush=True)
        if not all(done[i]["status"] == "ok" for i in (1, 2, 3)): wrong.append(e)
        for p in players:
            ends = [tuple(m) for m in p.report()["moments"] if m[0] == ("finish" if e.endswith("m") or "hurdles" in e else "landing") and m[1] < 100]
            if len(ends) != len(set(ends)) and ends and ends[0][0] == "finish": wrong.append((e, p.name, ends))
    assert not wrong, wrong


def test_eight(s):
    """Eight players race and jump, and a ninth is told that the game is full."""
    players = gather(s, 8, delay=0.03, jitter=0.02, loss=0.02)
    h = players[0]
    ninth = s.player("Ivy"); ninth.call("join_session", f"{s.code}@127.0.0.1:{s.port}")
    assert "full" in ninth.wait(lambda m: "failed" in m)["failed"]
    marks = begin(players); s.relay.bytes = 0; start = time.time()
    time.sleep(8); rate = s.relay.bytes / (time.time() - start) / 1000
    done = same_results(players, marks)
    assert len(done) == 8 and all(r["status"] == "ok" for r in done.values()), done
    r = [p.report() for p in players]
    guns = [x["gun"] for x in r]
    assert max(guns) - min(guns) < 0.05, guns
    least = min(n for x in r[1:] for n in x["states"].values())
    assert all(len(x["states"]) == 7 for x in r) and least > 100, [x["states"] for x in r]
    assert rate < 120, f"{rate:.0f} kB/s"
    marks = [p.mark() for p in players]
    h.call("start_event"); done = same_results(players, marks)
    assert all(abs(done[i]["mark"] - (5.03 + i * 0.1)) < 0.001 for i in range(1, 9)), done
    for p in players:
        seen = p.report()["attempts"]
        assert len(seen) == 8 and all(len(x) == 3 for x in seen.values()), seen
    print(f"    eight players: {rate:.0f} kB/s through the host, both ways together; guns within {1000 * (max(guns) - min(guns)):.0f} ms")


def test_dropout(s):
    """A link dies in the middle of the race. The runner runs on, comes back and keeps the mark. Another crashes and comes back."""
    players = gather(s, 3, delay=0.03)
    h, a, b = players
    marks = begin(players)
    a.until(lambda r: r["event_clock"] > 2)
    m = a.mark(); s.relay.cut = True
    for p in (a, b): p.order(do="mailbox", url="http://127.0.0.1:9")  # or the game finds another way round within seconds
    a.state("reconnecting", 20, m)
    h.until(lambda r: not seat(r, "Bob")["connected"])
    time.sleep(2); s.relay.cut = False
    for p in (a, b): p.order(do="mailbox", url=s.box.url)
    done = same_results(players, marks, 60)
    assert all(done[i]["status"] == "ok" and done[i]["mark"] < 14 for i in (1, 2, 3)), done
    assert a.report()["starts"] == 1, "the event was loaded again"
    # A crash in the next event: the game starts again, joins with the code, and gets the same id, the contest and the tries so far.
    a.order(do="play"); marks = [p.mark() for p in players]
    h.call("start_event"); a.state("in_event", 20, marks[1])
    a.until(lambda r: r["event_clock"] > 1.5)
    crash(s, a); h.until(lambda r: not seat(r, "Bob")["connected"], 30)
    a = s.player("Bob"); a.call("join_session", f"{s.code}@127.0.0.1:{s.port}")
    done = same_results([h, a, b], [marks[0], 0, marks[2]])
    assert done[2]["status"] == "ok", done
    r = a.report()
    assert r["id"] == 2 and set(r["contest"]["done"]) == {"100m", "long_jump"}, r["contest"]
    # A quick restart in the lobby, before the host has missed the old link.
    crash(s, a); a = s.player("Bob"); a.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); a.state("lobby")
    h.call("set_options", {"note": 1})
    for p in (a, b): p.until(lambda r: r["options"].get("note") == 1)
    r = h.until(lambda r: len(r["roster"]) == 3 and all(x["connected"] for x in r["roster"]))
    assert seat(r, "Bob")["id"] == 2, r["roster"]
    # A second copy on the same computer is somebody else, and the first one stays.
    twin = Player(s, "Bob", called="Twin"); s.players.append(twin)
    twin.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); twin.state("lobby")
    r = h.until(lambda r: len(r["roster"]) == 4); assert sorted(x["id"] for x in r["roster"]) == [1, 2, 3, 4], r["roster"]
    # The host's computer dies.
    m = a.mark(); h.proc.kill(); a.state("reconnecting", 30, m)


def test_another_day(s):
    """The host's computer stops in the middle of an event, and the contest goes on from its save with the same code. Then
    everyone goes home, and next day two of the three play it to the end, the places and points still theirs."""
    players = gather(s, 3, delay=0.02); h, a, b = players
    marks = begin(players, rivals=4, events=["100m", "long_jump", "shot_put"]); first = same_results(players, marks)
    code = s.code; marks = [p.mark() for p in players]
    h.call("start_event"); a.state("in_event", 20, marks[1])
    crash(s, h); a.state("reconnecting", 30, marks[1]); m = [p.mark() for p in players]
    h = s.player("Ann"); h.order(do="saved"); saved = h.wait(lambda m: "saved" in m)["saved"]
    assert len(saved) == 1 and saved[0]["events_done"] == 1 and saved[0]["next_event"] == "long_jump" and saved[0]["players"] == ["Ann", "Bob", "Cat"], saved
    h.call("host_session", {"resume": saved[0]["file"]})
    assert h.wait(lambda m: m.get("state") == "lobby")["code"] == code
    for p, x in zip((a, b), m[1:]): p.state("lobby", 90, x)
    players = [h, a, b]; h.until(lambda r: len(r["roster"]) == 3)
    marks = [p.mark() for p in players]; h.call("start_event"); same_results(players, marks)
    m = a.mark(); h.call("leave_session"); said = a.wait(lambda m: "failed" in m, 20, m)["failed"]
    assert "saved on their computer" in said and code in said, said
    crash(s, h); crash(s, a); crash(s, b)
    h = s.player("Ann"); h.order(do="saved"); saved = h.wait(lambda m: "saved" in m)["saved"]; assert saved[0]["events_done"] == 2, saved
    h.call("host_session", {"resume": saved[0]["file"]}); h.state("lobby"); time.sleep(1)
    b = s.player("Cat"); b.call("join_session", code); b.state("lobby")
    r = b.report(); assert r["id"] == 3 and set(r["contest"]["done"]) == {"100m", "long_jump"}, r
    players = [h, b]; marks = [p.mark() for p in players]
    h.order(do="play", fake=False); b.order(do="play", fake=False)
    h.call("start_event"); done = same_results(players, marks, 200)
    assert 2 not in done and done[1]["status"] == done[3]["status"] == "ok", done
    assert {x["id"]: x for x in b.report()["contest"]["done"]["100m"]} == {k: v for k, v in first.items()}
    h.order(do="saved"); assert h.wait(lambda m: "saved" in m, 20, marks[0])["saved"] == [], "a finished contest is still offered"


def test_whole_game(s):
    """The complete game with its menus, from the title to the final standings: hosting, joining, a dropout in the race, and
    somebody who comes in the middle."""
    def open_game(name):
        p = Player(s, name, ["--whole-game"]); s.players.append(p); return p
    def page(p, name, limit=60): return p.until(lambda r: r["page"] == name, limit)
    def ui(p, on, call, *args, **more): p.order(do="ui", on=on, call=call, args=list(args), **more)
    h, a = open_game("Ann"), open_game("Bob")
    page(h, "title"); ui(h, "screens", "show_page", "setup", set={"solo": False}); ui(h, "page", "_go")
    s.code = h.wait(lambda m: m.get("state") == "lobby")["code"]; page(h, "lobby")
    s.port = h.report()["port"]; relay = Relay(("127.0.0.1", s.port), delay=0.04, jitter=0.03, loss=0.03)
    time.sleep(1); ui(a, "screens", "show_page", "join"); ui(a, "page", "_go", code=f"{s.code}@127.0.0.1:{relay.port}")
    page(a, "lobby"); ui(a, "page", "_toggle_ready"); h.until(lambda r: seat(r, "Bob")["ready"])
    marks = [h.mark(), a.mark()]
    ui(h, "screens", "start_contest", set={"plan": {"rivals": 6, "difficulty": "normal", "seed": 3, "events": ["100m", "long_jump"]}})
    a.until(lambda r: r["event_clock"] > 2 and r["page"] == "" and r["playing"])
    relay.cut = True; m = a.mark(); a.state("reconnecting", 20, m); relay.cut = False
    c = open_game("Cat"); ui(c, "screens", "show_page", "join"); ui(c, "page", "_go", code=s.code)
    done = same_results([h, a], marks); assert done[1]["status"] == done[2]["status"] == "ok", done
    for p in (h, a): page(p, "results")
    c.until(lambda r: r["state"] == "lobby")
    marks = [p.mark() for p in (h, a, c)]
    ui(h, "screens", "next_event")
    c.until(lambda r: r["playing"] and r["state"] == "in_event", 30)
    done = same_results([h, a, c], marks, 200); assert all(done[i]["status"] == "ok" for i in (1, 2, 3)), done
    for p in (h, a, c): page(p, "ceremony", 90); ui(p, "page", "back"); page(p, "results")
    ui(h, "page", "_to_lobby")
    for p in (h, a, c): page(p, "lobby")
    ui(h, "screens", "leave")
    for p in (a, c): page(p, "title")


def test_levels(s):
    """Everybody has a level of their own. A change during an event counts from the next one, and the save keeps it."""
    players = gather(s, 3, delay=0.02); h, a, b = players
    level = lambda p, to: p.order(do="setting", key="gameplay/level", value=to)
    # Known from the first moment, because the host may start at once.
    s.relay.delay = 0.6; d = s.player("Dan"); level(d, "hard"); d.call("join_session", f"{s.code}@127.0.0.1:{s.relay.port}")
    assert seat(h.until(lambda r: seat(r, "Dan")), "Dan")["level"] == "hard"
    s.relay.delay = 0.02; d.state("lobby")
    d.call("leave_session"); h.until(lambda r: len(r["roster"]) == 3)
    h.call("set_options", {"note": 1}); level(a, "hard"); level(b, "wizard")
    for p in players: p.until(lambda r: [x["level"] for x in r["roster"]] == ["beginner", "hard", "normal"])
    marks = begin(players)
    for p in players: assert p.report()["levels"] == ["beginner", "hard", "normal"], p.report()["levels"]
    level(a, "easy"); level(h, "hard")
    b.until(lambda r: [x["level"] for x in r["roster"]] == ["hard", "easy", "normal"])
    for p in players: assert p.report()["levels"] == ["beginner", "hard", "normal"], "changed during the event"
    same_results(players, marks)
    marks = [p.mark() for p in players]; h.call("start_event")
    for p, m in zip(players, marks): p.state("in_event", 20, m); assert p.report()["levels"] == ["hard", "easy", "normal"], p.report()["levels"]
    crash(s, a); time.sleep(1); a = s.player("Bob"); level(a, "easy"); a.call("join_session", f"{s.code}@127.0.0.1:{s.port}")
    a.until(lambda r: r["levels"] == ["hard", "easy", "normal"])
    same_results([h, a, b], [marks[0], 0, marks[2]])
    assert [p["level"] for p in b.report()["contest"]["players"]] == ["hard", "easy", "normal"]


def test_goodbye(s):
    """Over a link that loses a third of everything, and without the introduction service, all still hear that the host has left."""
    players = gather(s, 4, delay=0.05, jitter=0.03); h = players[0]
    for p in players[1:]: p.order(do="mailbox", url="http://127.0.0.1:9")
    for again in range(3):
        marks = begin(players); players[1].until(lambda r: r["event_clock"] > 1)
        m = [p.mark() for p in players]; s.relay.loss = 0.33; h.call("leave_session")
        for p, x in zip(players[1:], m[1:]): assert "closed the game" in p.wait(lambda m: "failed" in m, 8, x)["failed"]
        s.relay.loss = 0.0; m = h.mark(); h.call("host_session", {}); s.code = h.wait(lambda m: m.get("state") == "lobby", 40, m)["code"]
        s.port = h.report()["port"]; s.relay.target = ("127.0.0.1", s.port)   # the same one, unless another test runs beside this
        for p in players[1:]: x = p.mark(); p.call("join_session", f"{s.code}@127.0.0.1:{s.relay.port}"); p.state("lobby", 40, x)
        h.until(lambda r: len(r["roster"]) == 4)


def test_gone_for_good(s):
    """Somebody leaves in the middle of a race, and another stands still. The race still ends, and the contest goes on without the first."""
    players = gather(s, 4, delay=0.02)
    h, a, b, c = players
    b.order(do="play", plays=False)
    marks = begin(players)
    a.until(lambda r: r["event_clock"] > 1); a.order(do="quit")
    late = s.player("Ivy")
    h.until(lambda r: not seat(r, "Bob")["connected"], 30)
    late.call("join_session", f"{s.code}@127.0.0.1:{s.port}"); late.state("lobby")
    assert seat(late.report(), "Ivy")["waiting"]
    stay = [h, b, c, late]
    done = same_results(stay, [marks[0], marks[2], marks[3], 0], 90)
    assert [done[i]["status"] for i in (1, 2, 3, 4)] == ["ok", "dnf", "dnf", "ok"], done
    assert [x["name"] for x in h.report()["roster"]] == ["Ann", "Cat", "Dan", "Ivy"]
    b.order(do="play", plays=True); marks = [p.mark() for p in stay]; start = time.time()
    h.call("start_event"); done = same_results(stay, marks)
    assert done[5]["status"] == "ok" and time.time() - start < 15, done
    assert done.get(2, {"status": "dnf"})["status"] == "dnf", done


def test_cheat(s):
    """A mark nobody could have run doesn't count, and neither does a time that hasn't passed yet."""
    players = gather(s, 3)
    h, a, b = players
    marks = begin(players)
    a.until(lambda r: r["event_clock"] > 1)
    a.order(do="claim", mark=5.0); b.order(do="claim", mark=10.0)
    done = same_results(players, marks)
    assert [done[i]["status"] for i in (1, 2, 3)] == ["ok", "dnf", "dnf"], done
    assert [m for m in b.said() if "can't be right" in m.get("notice", "")]


def test_slow_loading(s):
    """A computer that freezes while loading is waited for, and both hear the gun together."""
    players = gather(s, 2, delay=0.02)
    h, a = players
    a.order(do="play", load_s=6.0)
    h.call("start_contest", {"events": ["100m"], "seed": 3}); marks = [p.mark() for p in players]
    h.call("start_event"); a.state("loading", 20, marks[1]); a.order(do="stop", ms=12000)
    for p, m in zip(players, marks): p.state("in_event", 40, m)
    a.order(do="stop", ms=700)   # and stutters before the gun
    same_results(players, marks)
    guns = [p.report()["gun"] for p in players]
    assert abs(guns[0] - guns[1]) < 0.05, guns
    assert not [m for m in a.said() if m.get("state") == "reconnecting"]


def test_stopped(s):
    """The host stops an event, then the whole contest, and everybody stays together."""
    players = gather(s, 3, delay=0.02)
    marks = begin(players); m = [p.mark() for p in players]
    players[0].call("cancel_event")
    for p, x in zip(players, m): p.wait(lambda m: "cancelled" in m, 20, x); p.until(lambda r: r["state"] == "lobby" and r["contest"])
    marks = [p.mark() for p in players]
    players[0].call("start_event"); done = same_results(players, marks); assert len(done) == 3
    players[0].call("return_to_lobby")
    for p in players: p.until(lambda r: r["state"] == "lobby" and not r["contest"] and len(r["roster"]) == 3)


def run(name, test):
    s = Session()
    start = time.time()
    try: test(s); problem = ""
    except Exception: problem = traceback.format_exc(limit=-2)
    errors = s.close()
    if problem or errors:
        print("FAIL", name, problem, *errors[:8], f"(logs in {s.dir})", sep="\n    ", flush=True)
        return False
    shutil.rmtree(s.dir); print(f"ok   {name} ({time.time() - start:.0f}s)", flush=True)
    return True


if __name__ == "__main__":
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    tests = [(n, t) for n, t in globals().items() if n.startswith("test_") and wanted in n]
    with concurrent.futures.ThreadPoolExecutor(1) as pool:  # timing is measured, so one at a time
        results = list(pool.map(lambda nt: run(*nt), tests))
    sys.exit(0 if results and all(results) else 1)
