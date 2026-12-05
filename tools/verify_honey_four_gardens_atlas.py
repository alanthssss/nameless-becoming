#!/usr/bin/env python3
"""Check that a displayed skill route cannot be mistaken for an unrelated skill."""
import json
import math
from html.parser import HTMLParser
from itertools import pairwise
from pathlib import Path

ATLAS = Path(__file__).resolve().parents[1] / "docs/design/honey-four-gardens-atlas.html"


class Catalog(HTMLParser):
    def __init__(self):
        super().__init__()
        self.in_records = False
        self.text = ""

    def handle_starttag(self, tag, attrs):
        if tag == "script":
            self.in_records = dict(attrs).get("class") == "records"

    def handle_endtag(self, tag):
        if tag == "script":
            self.in_records = False

    def handle_data(self, data):
        if self.in_records:
            self.text += data


def clearance(start, end, point):
    dx, dy = end[0] - start[0], end[1] - start[1]
    along = ((point[0] - start[0]) * dx + (point[1] - start[1]) * dy) / (dx * dx + dy * dy)
    t = max(0, min(1, along))
    return math.hypot(point[0] - start[0] - t * dx, point[1] - start[1] - t * dy)


def verify(data):
    nodes = {n["id"]: n for n in data["cells"]}
    owner = {r["id"]: n["id"] for n in nodes.values() for r in n["ranks"]}
    positions = {k: tuple(n["xy"]) for k, n in nodes.items()}
    assert len(nodes) == len(data["cells"]) == len(set(positions.values())), "Duplicate skill or position"
    assert len({n["coord"] for n in nodes.values()}) == len(nodes), "Duplicate locator"
    relations = {}
    for n in nodes.values():
        for r in n["ranks"]:
            clauses = {"all": r["all"], "any": r["any"], "count": (r["count"] or {}).get("ids", [])}
            for kind, ids in clauses.items():
                for rid in ids:
                    parent = owner[rid]
                    if parent != n["id"]:
                        relations.setdefault((parent, n["id"]), set()).add(kind)

    primary = [tuple(edge) for edge in data["primary"]]
    assert len(primary) == len(set(primary)), "Duplicate main route"
    for edge in primary:
        assert data["primaryKind"]["/".join(edge)] in relations[edge], edge
    for key in data["paths"]:
        assert tuple(key.split("/")) in relations, f"Unknown route {key}"
    # The view draws the roadmap at a uniform scale. Check distances in its original grid.
    pitch = min(math.dist(a, b) for a in positions.values() for b in positions.values() if a != b)
    closest = math.inf
    for source, target in relations:
        start, finish = positions[source], positions[target]
        key = source + "/" + target
        route = [tuple(p) for p in data["paths"].get(key, [start, finish])]
        assert len(route) >= 2 and route[0] == start and route[-1] == finish, key
        for a, b in pairwise(route):
            assert a != b, f"Zero-length segment in {key}"
            for other, pos in positions.items():
                if other in (source, target):
                    continue
                gap = clearance(a, b, pos) / pitch
                closest = min(gap, closest)
                assert gap >= 0.32, f"{key} runs too close to {other} ({gap:.3f} grid units)"
    print(f"{len(nodes)} positions, {len(primary)} main routes, {len(relations)} distinct prerequisite pairs")
    print(f"Nearest unrelated center across every route: {closest:.3f} grid units")


if __name__ == "__main__":
    parser = Catalog()
    parser.feed(ATLAS.read_text())
    verify(json.loads(parser.text))
