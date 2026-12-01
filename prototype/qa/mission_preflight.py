#!/usr/bin/env python3
"""Read-only checks of the prototype room JSON. No Godot import or character rules."""
import argparse
from collections import deque
from dataclasses import dataclass
import json
import math
from pathlib import Path
import sys

ROOMS = (("entry", "clear"), ("relay", "deliver"), ("apex", "boss"))
FLOOR_X, FLOOR_Y, FLOOR_H = 74, 260, 350
BASE_WIDTH, ENTRY_WIDTH = 1132, 1470
PLAYER_START = (190, 385)
EXIT_DEFAULT = (1150, 390)
RELAY_PROP = [625, 430, 100, 38, 2]
WALK_RADIUS, STEP = 12, 8
MAX_CONTROLS = 64


def number(v):
    return (type(v) is int and v.bit_length() <= 53) or (type(v) is float and math.isfinite(v))


def integer(v):
    return number(v) and int(v) == v


@dataclass(frozen=True)
class Rect:
    x: float
    y: float
    w: float
    h: float

    def includes(self, pos, pad=0):
        x, y = pos
        return self.x-pad <= x < self.x+self.w+pad and self.y-pad <= y < self.y+self.h+pad

    def nearest(self, p):
        return (max(self.x, min(self.x+self.w, p[0])), max(self.y, min(self.y+self.h, p[1])))


def distance(a, b):
    return math.hypot(a[0]-b[0], a[1]-b[1])


def lands_on_cover(a, b, rects):
    steps = max(1, math.ceil(distance(a, b) / 5))
    return any(
        r.includes((a[0]+(b[0]-a[0]) * i/steps, a[1]+(b[1]-a[1]) * i/steps))
        for i in range(steps) for r in rects
    )


def reachable(floor, start, cover):
    """Conservative connected sample of legal positions, checking each short edge."""
    def free(p):
        return floor.includes(p, -WALK_RADIUS) and not any(r.includes(p, WALK_RADIUS) for r in cover)
    if not free(start):
        return set()
    seen, todo = {start}, deque([start])
    while todo:
        x, y = todo.popleft()
        for dx, dy in ((STEP, 0), (-STEP, 0), (0, STEP), (0, -STEP)):
            nxt = (x+dx, y+dy)
            if nxt not in seen and free(nxt) and free((x+dx/2, y+dy/2)):
                seen.add(nxt)
                todo.append(nxt)
    return seen


def clearing(floor, walls, props):
    """Build a conservative route after removing only props with reachable shot approaches."""
    todo = list(props)
    visible = reachable(floor, PLAYER_START, walls+todo)
    blocked = list(todo)
    while todo and visible:
        cleared = []
        for prop in todo:
            other = walls+[r for r in todo if r is not prop]
            candidates = [(distance(p, prop.nearest(p)), p) for p in visible]
            # A shorter proof distance than the current prototype attack range.
            for span, p in sorted(q for q in candidates if 10 <= q[0] <= 180):
                if not lands_on_cover(p, prop.nearest(p), other):
                    cleared.append(prop)
                    break
        if not cleared:
            return visible, len(blocked)-len(todo), todo
        for prop in cleared:
            todo.remove(prop)
        visible = reachable(floor, PLAYER_START, walls+todo)
    return visible, len(blocked)-len(todo), todo


def validate(doc):
    if not isinstance(doc, dict):
        return ["root must be an object"], []
    errors, info = [], []
    rooms = doc.get("rooms")
    if not isinstance(rooms, list) or len(rooms) != len(ROOMS):
        return ["rooms must contain three entries: entry, relay, apex"], []
    for i, (expected_id, expected_goal) in enumerate(ROOMS):
        room = rooms[i]
        prefix = f"rooms[{i}] ({expected_id})"
        def fail(msg):
            errors.append(f"{prefix}: {msg}")
        if not isinstance(room, dict):
            fail("room must be an object")
            continue
        if (room.get("id"), room.get("goal")) != (expected_id, expected_goal):
            fail(f"expected stable id {expected_id!r} with goal {expected_goal!r}")
        for label in ("title", "brief"):
            if not isinstance(room.get(label), str) or not room[label].strip():
                fail(f"{label} must be nonempty text")
        width = room.get("walk_width", ENTRY_WIDTH if i == 0 else BASE_WIDTH)
        if not number(width) or not BASE_WIDTH <= width <= 2400:
            fail("walk_width must be between 1132 and 2400")
            continue
        floor = Rect(FLOOR_X, FLOOR_Y, width, FLOOR_H)

        def point(raw, key):
            if not isinstance(raw, list) or len(raw) != 2 or not all(number(v) for v in raw):
                fail(f"{key} must be a finite [x,y] pair")
                return None
            pos = tuple(raw)
            if not floor.includes(pos):
                fail(f"{key} lies outside the walkable room bounds")
                return None
            return pos

        def shapes(key, n, fallback):
            entries = room.get(key, fallback)
            if not isinstance(entries, list) or len(entries) > MAX_CONTROLS:
                fail(f"{key} must be a list of at most {MAX_CONTROLS} rectangular shapes")
                return []
            result = []
            for j, row in enumerate(entries):
                if not isinstance(row, list) or len(row) != n or not all(number(v) for v in row):
                    fail(f"{key}[{j}] has wrong shape or nonfinite values")
                    continue
                x, y, w, h = row[:4]
                if w <= 0 or h <= 0 or (n == 5 and (not integer(row[4]) or row[4] < 1)):
                    fail(f"{key}[{j}] needs positive size and, for props, positive integer HP")
                    continue
                if x < floor.x or y < floor.y or x+w > floor.x+floor.w or y+h > floor.y+floor.h:
                    fail(f"{key}[{j}] is not contained in the room")
                    continue
                result.append(Rect(x,y,w,h))
            return result

        walls = shapes("obstacles", 4, [])
        props = shapes("breakables", 5, [RELAY_PROP] if i == 1 else [])
        exits = point(room.get("exit", [EXIT_DEFAULT[0]+width-BASE_WIDTH, EXIT_DEFAULT[1]]), "exit")
        sentry_data = room.get("sentries", [])
        pop = []
        if not isinstance(sentry_data, list) or len(sentry_data) > 2:
            fail("sentries must be a list of at most two slots")
        else:
            for j, spawn in enumerate(sentry_data):
                a = point(spawn, f"sentries[{j}]")
                if a is not None:
                    pop.append(a)
            if len(set(pop)) != len(pop):
                fail("sentry spawn slots cannot share one coordinate")
            if any(w.includes(a,10) for a in pop for w in walls+props):
                fail("a sentry spawn intersects a blocker")
        if expected_goal == "clear":
            defeats = room.get("defeat_target", 10)
            if not integer(defeats) or not max(1,len(pop)) <= defeats <= 20:
                fail("defeat_target must be an integer in range from live spawn count through 20")
            if not pop:
                fail("elimination must have at least one valid sentry spawn")
        route, opened, remaining = clearing(floor, walls, props)
        if not route:
            fail("player spawn is blocked or outside the walkable room")
            continue

        def accessible(pos, reach, label, needs_los=False):
            if pos is None:
                return
            hits = [p for p in route if distance(p, pos) <= reach]
            if needs_los:
                hits = [p for p in hits if not lands_on_cover(p,pos,walls+remaining)]
            if not hits:
                fail(f"no reachable approach to {label} within {reach:g} px")

        accessible(exits, 63, "exit")
        if expected_goal == "deliver":
            accessible(point(room.get("core", [420,450]), "core"), 51, "relay core")
            accessible(point(room.get("socket", [1070,280]), "socket"), 53, "relay socket")
        elif expected_goal == "boss":
            accessible(point(room.get("spawn", [850,360]), "spawn"), 210, "Apex encounter", True)
        else:
            for j, target in enumerate(pop):
                accessible(target, 210, f"sentry slot {j+1}", True)
        info.append(f"{expected_id}: {len(route)} reachable samples, {opened}/{len(props)} reachable breakables")
    return errors, info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("layout", nargs="?", type=Path, default=Path(__file__).resolve().parents[1]/"content/rooms.json")
    args = parser.parse_args()
    try:
        data = json.loads(args.layout.read_text())
    except (OSError, ValueError) as error:
        print(f"ERROR: cannot read mission data: {error}", file=sys.stderr)
        return 1
    errors, info = validate(data)
    for line in info:
        print(line)
    for line in errors:
        print("ERROR:", line, file=sys.stderr)
    if not errors:
        print("PASS: schema and sampled objective routes; runtime playthrough still required.")
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
