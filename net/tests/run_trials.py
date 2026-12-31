#!/usr/bin/env python3
"""Whole contests of all ten events with the complete game and its menus, and everything going wrong on the way.

python3 net/tests/run_trials.py solo | two | three | eight [first event to play] [how many] [rounds, for solo]
Online trials run at the speed of life: a whole contest takes up to half an hour. Run solo, two and three side by side, and eight alone.
"""
import collections, json, sys, time, traceback
import run_online
from run_online import Player, Relay, Session, seat

EVENTS = ["100m", "long_jump", "shot_put", "high_jump", "400m", "110m_hurdles", "discus", "pole_vault", "javelin", "1500m"]
LEVELS = {"Ann": "normal", "Bob": "beginner", "Cat": "easy", "Dan": "hard", "Eve": "beginner", "Fay": "easy", "Gus": "normal", "Hal": "hard"}
FRIENDS = ["Bob", "Cat", "Dan", "Eve", "Fay", "Gus", "Hal"]
NOWHERE = "http://127.0.0.1:9"


class Trial:
    def __init__(self, extra=(), events=EVENTS, **bad):
        self.s, self.extra, self.events, self.bad = Session(), ["--whole-game", "--as-played"] + list(extra), events, bad
        self.p, self.relays, self.bad_lines, self.counts, self.start = {}, {}, [], collections.defaultdict(list), time.time()
        self.playing, self.levels = "", dict(LEVELS)

    def say(self, text): print(f"[{time.time() - self.start:5.0f} s] {text}", flush=True)

    # ---- people
    def open(self, name):
        p = self.p[name] = Player(self.s, name, self.extra)
        p.order(do="play", skill=0.45 + 0.07 * (len(name) + ord(name[0]) * 7 % 8))
        p.order(do="setting", key="gameplay/level", value=self.levels[name])
        self.page(p, "title"); return p
    def ui(self, p, on, call, *args, **more): p.order(do="ui", on=on, call=call, args=list(args), **more)
    def page(self, p, *names, limit=90): return p.until(lambda r: r["page"] in names, limit)
    def read_log(self, name, clean):
        p = self.p[name]
        text = (self.s.dir / f"{name}.log").read_text()
        for l in text.splitlines():
            if any(w in l for w in ("ERROR", "WARNING", "leaked", "still in use", "Orphan")): self.bad_lines.append(f"{name}{'' if clean else ' (killed)'} in {self.playing}: {l}")
        with open(self.s.dir / f"{name}.all.log", "a") as f: f.write(text)
        for end in ("out", "in"): (self.s.dir / f"{name}.{end}").unlink(missing_ok=True)
    def crash(self, name):
        p = self.p[name]; p.proc.kill(); p.proc.wait(); self.read_log(name, False)
    def quit(self, name):
        p = self.p[name]; p.order(do="quit")
        try: p.proc.wait(30)
        except Exception: self.bad_lines.append(f"{name}: didn't close"); p.proc.kill(); p.proc.wait()
        if p.proc.returncode: self.bad_lines.append(f"{name}: closed with code {p.proc.returncode}")
        self.read_log(name, True)
    def census(self, where):
        for name, p in self.p.items():
            p.n += 1; p.order(do="census", id=p.n)
            c = p.wait(lambda m: m.get("census") == p.n)
            self.counts[name].append((where, c["mb"], int(c["objects"]), int(c["nodes"]), int(c["orphans"]), int(c["resources"])))

    # ---- getting together
    def host(self, name="Ann"):
        h = self.open(name)
        self.ui(h, "screens", "show_page", "setup", set={"solo": False}); self.ui(h, "page", "_go")
        self.at_home(h)
        return h
    def at_home(self, h):
        self.code = h.wait(lambda m: m.get("state") == "lobby")["code"]; r = self.page(h, "lobby")
        for relay in self.relays.values(): relay.target = ("127.0.0.1", r["port"])
        self.port = r["port"]
    def join(self, name):
        if name not in self.relays: self.relays[name] = Relay(("127.0.0.1", self.port), **self.bad)
        p = self.p[name]
        p.order(do="mailbox", url=NOWHERE)   # or the game would find a better way round the relay
        self.ui(p, "screens", "show_page", "join"); self.ui(p, "page", "_go", code=f"{self.code}@127.0.0.1:{self.relays[name].port}")
    def all_there(self): self.p["Ann"].until(lambda r: len(r["roster"]) == len(self.p) and all(x["connected"] for x in r["roster"]), 90)

    # ---- an event
    def clock(self, p, at, limit=60): return p.until(lambda r: r["playing"] and r["state"] == "in_event" and r["event_clock"] > at, limit)
    def go(self):
        h = self.p["Ann"]; r = h.report()
        marks = {n: p.mark() for n, p in self.p.items()}
        self.ui(h, "screens", "next_event" if r["contest"] else "start_contest")
        for n, p in self.p.items(): p.state("in_event", 60, marks[n])
        for n, p in self.p.items():
            levels = {x["name"]: x["level"] for x in p.report()["contest"]["players"] if x["name"] in self.p}
            if levels != {x: self.levels[x] for x in self.p}: self.bad_lines.append(f"{self.playing}: {n} has the levels {levels}")
    def finish(self, event, limit=900):
        """Waits for the results on every computer and compares everything in them."""
        end = time.time() + limit
        while True:
            r = {n: p.report() for n, p in self.p.items()}
            if all(event in x["contest"].get("done", {}) for x in r.values()): break
            if time.time() > end:
                for n, x in r.items(): x.pop("watched"); x.pop("states"); print("   ", n, json.dumps(x)[:3000])
                raise AssertionError(f"{event} never ended for " + ", ".join(n for n, x in r.items() if event not in x["contest"].get("done", {})))
            time.sleep(1)
        for x in r.values():
            for who in x["contest"]["players"] + x["standings"]: who.pop("kind")
        first = r["Ann"]
        for n, x in r.items():
            for what in ("contest", "standings"):
                if x[what] != first[what]: self.bad_lines.append(f"{event}: {n} has another {what}: {json.dumps(x[what])[:1500]} instead of {json.dumps(first[what])[:1500]}")
        for n, p in self.p.items(): self.page(p, "results", "ceremony", limit=90)
        players = {x["id"]: x["name"] for x in first["contest"]["players"]}
        done = {players[x["id"]]: (x["mark"], x["status"], x["points"]) for x in first["contest"]["done"][event] if x["id"] in players}
        self.say(f"{event}: " + ", ".join(f"{n} {m[0]} {m[1]} {m[2]}" for n, m in done.items()) + f"; {len(first['contest']['done'][event])} in the list")
        self.census(event)
        return done
    def end(self):
        self.playing = "closing"
        for p in self.p.values() if len(self.events) > 1 else []: self.page(p, "ceremony"); self.ui(p, "page", "back"); self.page(p, "results")
        self.census("standings")

    # ---- what goes wrong
    def outage(self, who, at, seconds):
        p = self.p[who]; self.clock(p, at); self.relays[who].cut = True; time.sleep(seconds); self.relays[who].cut = False
        if p.report()["state"] != "in_event": p.until(lambda r: r["state"] in ("in_event", "lobby"), 60)
    def menus(self, at=2):
        for p in self.p.values(): self.clock(p, at); self.ui(p, "screens", "show_page", "pause")
        for p in self.p.values(): r = self.page(p, "pause"); assert not r["paused"], "an online event stands still"
        for p in self.p.values(): self.ui(p, "screens", "show_page", "help"); self.page(p, "help"); self.ui(p, "page", "back")
        time.sleep(1)
        for p in self.p.values(): self.ui(p, "screens", "close_page")
    def crash_friend(self, who, at):
        self.clock(self.p[who], at); self.crash(who); time.sleep(3); self.open(who); self.join(who)
        self.p[who].until(lambda r: r["state"] in ("in_event", "lobby") and r["contest"], 60)
    def leave_friend(self, who, at):
        p = self.p[who]; self.clock(p, at); self.ui(p, "screens", "show_page", "pause"); self.ui(p, "screens", "leave"); self.page(p, "title")
        time.sleep(4); self.join(who); p.until(lambda r: r["state"] in ("in_event", "lobby") and r["contest"], 60)
    def call_off(self, at):
        h = self.p["Ann"]; self.clock(h, at); self.ui(h, "screens", "show_page", "pause"); self.page(h, "pause"); self.ui(h, "page", "_do", "cancel_event")
        for p in self.p.values(): self.page(p, "results", "lobby")
        time.sleep(2); self.go()
    def host_dies(self, at):
        """The host's computer stops. The others keep trying, and are back in the lobby when the save is opened again."""
        self.clock(self.p["Ann"], at); self.crash("Ann"); time.sleep(5)
        h = self.open("Ann"); self.go_on(h, False); self.all_there(); time.sleep(2); self.go()
    def host_leaves(self, at):
        """The host goes home from the pause menu, and everybody comes back another day."""
        h = self.p["Ann"]; self.clock(h, at); self.ui(h, "screens", "show_page", "pause"); self.ui(h, "screens", "leave"); self.page(h, "title")
        for p in self.p.values(): self.page(p, "title")
        h.order(do="call", method="get_state"); self.go_on(h, False)
        for n in self.p:
            if n != "Ann": self.join(n)
        self.all_there(); time.sleep(2); self.go()
    def go_on(self, h, solo):
        mark = h.mark()
        self.ui(h, "screens", "show_page", "saved", set={"solo": solo}); self.page(h, "saved"); self.ui(h, "page", "_go_on", 0)
        if not solo: h.wait(lambda m: m.get("state") == "lobby", 40, mark); self.at_home(h)
    def freeze(self, who, at, ms): self.clock(self.p[who], at); self.p[who].order(do="stop", ms=ms); time.sleep(ms / 1000)
    def stand_still(self, who):
        """Somebody has gone to make tea. The host stops waiting."""
        h = self.p["Ann"]; self.p[who].order(do="play", plays=False); self.clock(h, 17)
        self.ui(h, "screens", "show_page", "pause"); self.ui(h, "page", "_do", "end_waiting"); time.sleep(2); self.p[who].order(do="play", plays=True)
    def other_level(self, who, at, level):
        """Counts from the next event."""
        self.clock(self.p[who], at); self.levels[who] = level; self.p[who].order(do="setting", key="gameplay/level", value=level)
    def late(self, who, at): self.clock(self.p["Ann"], at); self.open(who); self.join(who); self.p[who].until(lambda r: r["state"] == "lobby" and r["contest"])

    def close(self):
        self.playing = "closing"
        for name in list(self.p):
            if self.p[name].proc.poll() is None: self.quit(name)
            else: self.read_log(name, False)
        for name, rows in self.counts.items():
            print(f"  {name}: where, MB, objects, nodes, orphans, resources")
            for row in rows: print("    %-14s %7.1f %7d %6d %4d %6d" % row)
        print("  files in", self.s.dir)
        seen = collections.Counter(self.bad_lines)
        for line, n in seen.items(): print(f"  WRONG x{n}: {line}")
        return not seen


def online(names, plan, wrong, bad, events):
    t = Trial(events=events, **bad)
    try:
        t.host()
        for n in names: t.open(n); t.join(n); t.page(t.p[n], "lobby")
        t.all_there()
        t.ui(t.p["Ann"], "screens", "get_class", set={"plan": {"rivals": plan["rivals"], "difficulty": "normal", "seed": 11, "events": events}})
        for e in events:
            t.playing = e; t.go()
            for what in wrong.get(e, []):
                t.say(f"{e}: {what[0]} {what[1:]}"); getattr(t, what[0])(*what[1:])
            t.finish(e)
        t.end(); t.say("the contest is over")
        t.ui(t.p["Ann"], "page", "_to_lobby")
        for p in t.p.values(): t.page(p, "lobby")
        t.census("lobby"); t.ui(t.p["Ann"], "screens", "leave")
        for p in t.p.values(): t.page(p, "title")
        t.census("title")
        good = True
    except Exception: traceback.print_exc(); good = False
    return t.close() and good


def two(events):
    return online(["Bob"], {"rivals": 20}, {"100m": [("outage", "Bob", 2, 4)], "long_jump": [("menus",)], "shot_put": [("host_leaves", 6)], "high_jump": [("crash_friend", "Bob", 20)],
        "400m": [("freeze", "Bob", 5, 1500), ("freeze", "Ann", 15, 1500)], "110m_hurdles": [("call_off", 3)], "discus": [("host_dies", 8)], "pole_vault": [("outage", "Bob", 30, 20)],
        "javelin": [("leave_friend", "Bob", 5)], "1500m": [("outage", "Bob", 30, 8)]}, {"delay": .06, "jitter": .05, "loss": .06}, events)


def three(events):
    return online(["Bob", "Cat"], {"rivals": 12}, {"100m": [("late", "Dan", 1)], "long_jump": [("crash_friend", "Bob", 6)], "shot_put": [("outage", "Cat", 5, 15)], "high_jump": [("freeze", "Cat", 10, 6000)],
        "400m": [("outage", "Bob", 15, 6), ("menus", 20), ("other_level", "Bob", 25, "easy")], "110m_hurdles": [("host_dies", 4)], "discus": [("call_off", 5)], "pole_vault": [("menus",), ("leave_friend", "Cat", 25)],
        "javelin": [("host_leaves", 5)], "1500m": [("crash_friend", "Dan", 40), ("menus", 60)]}, {"delay": .1, "jitter": .06, "loss": .04}, events)


def eight(events):
    return online(FRIENDS, {"rivals": 20}, {"100m": [("outage", "Hal", 2, 5)], "long_jump": [("menus",)], "shot_put": [("crash_friend", "Gus", 6)], "high_jump": [("outage", "Dan", 20, 10)],
        "400m": [("stand_still", "Eve")], "110m_hurdles": [("host_dies", 3)], "discus": [("leave_friend", "Fay", 6)], "pole_vault": [("menus",)], "javelin": [("host_leaves", 4)],
        "1500m": [("outage", "Bob", 30, 5)]}, {"delay": .04, "jitter": .03, "loss": .03}, events)


def solo(events, rounds=2):
    """Alone with 20 rivals, twice or more, as fast as the computer can. Pauses in every event, saves, a crash, and starting again."""
    t = Trial([], events)
    run_online.SCREEN = ["--headless", "--fixed-fps", "60"]
    good = False
    try:
        h = t.open("Ann")
        t.ui(h, "screens", "show_page", "setup", set={"solo": True}); t.page(h, "setup")
        t.ui(h, "page", "_go", set={"plan": {"rivals": 20, "difficulty": "hard", "seed": 5, "events": events}})
        for round in range(1, rounds + 1):
            for i, e in enumerate(events):
                h = t.p["Ann"]; t.playing = e
                if i: t.ui(h, "screens", "next_event")
                elif round > 1: t.ui(h, "screens", "again")
                t.clock(h, 1); t.ui(h, "screens", "show_page", "pause"); a = t.page(h, "pause"); time.sleep(.5); b = h.report()
                if not a["paused"] or a["event_clock"] != b["event_clock"]: t.bad_lines.append(f"{e}: the pause doesn't stop the event ({a['event_clock']} to {b['event_clock']})")
                t.ui(h, "screens", "show_page", "help"); t.page(h, "help"); t.ui(h, "page", "back"); t.page(h, "pause")
                if round == 1 and i in (0, 4):
                    t.say(f"{e}: start the contest again" if i == 0 else f"{e}: leave and go on from the save")
                    if i == 0: t.ui(h, "screens", "again")
                    else: t.ui(h, "screens", "leave"); t.page(h, "title"); t.go_on(h, True)
                    t.clock(h, 0.2)
                elif round == 1 and i == 7:
                    t.say(f"{e}: the computer stops"); t.crash("Ann"); h = t.open("Ann"); t.go_on(h, True); t.clock(h, 0.2)
                else: t.ui(h, "page", "back")
                t.finish(e)
            t.end()
        t.ui(h, "screens", "leave"); t.page(h, "title"); t.census("title"); good = True
    except Exception: traceback.print_exc()
    return t.close() and good


if __name__ == "__main__":
    first = EVENTS.index(sys.argv[2]) if len(sys.argv) > 2 else 0
    many = int(sys.argv[3]) if len(sys.argv) > 3 else 10
    ok = {"solo": solo, "two": two, "three": three, "eight": eight}[sys.argv[1]](EVENTS[first:first + many], *map(int, sys.argv[4:5]))
    print("TRIAL", sys.argv[1], "OK" if ok else "BAD"); sys.exit(0 if ok else 1)
