#!/usr/bin/env python3
"""Import the approved atlas into the game, or verify the shipped offline copy."""
import argparse
import hashlib
import json
import subprocess
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "prototypes/swarm-flight/region_game/four_gardens.json"
DESIGN_COMMIT = "0d6d66235a8ffb4cd5e2f4b6249bc5bf60990e7b"
DESIGN_FILE = "docs/design/honey-four-gardens-atlas.html"
SOURCE_SHA256 = "e0323c3277f86f8eec66397a585a79651904fbbcd0ec464e670f1d2fefebe25b"
LIVE_IDS = {
    "gather1", "gather2", "reach", "twin", "beat", "bag1", "bag2",
    "wings1", "wings2", "supply1", "supply2", "meadow", "market", "reserve",
}


class AtlasRecords(HTMLParser):
    def __init__(self):
        super().__init__()
        self.reading = False
        self.parts = []

    def handle_starttag(self, tag, attrs):
        if tag == "script":
            self.reading = dict(attrs).get("class") == "records"

    def handle_endtag(self, tag):
        if tag == "script":
            self.reading = False

    def handle_data(self, data):
        if self.reading:
            self.parts.append(data)


def import_atlas(source):
    if hashlib.sha256(source).hexdigest() != SOURCE_SHA256:
        raise ValueError("The input differs from the pinned Four Gardens design revision")
    parser = AtlasRecords()
    parser.feed(source.decode("utf-8"))
    # The main game now uses butterflies and pollen at the pond, and a chipmunk
    # in the planned forest. Keep skill IDs, prices and links from the design.
    text = "".join(parser.parts)
    for old, new in (("蚊翅鳞", "蝶粉"), ("小蚊", "蝴蝶"), ("松鼠", "花栗鼠")):
        text = text.replace(old, new)
    atlas = json.loads(text)
    cells = {cell["id"]: cell for cell in atlas["cells"]}
    cells["reserve"]["ranks"][0]["effect"] = "在书台备好花蜜，再到庭院蜜铺右边的石台，亲手按上第一罐的蜡封。"
    return atlas


def validate(atlas):
    cells = {cell["id"]: cell for cell in atlas["cells"]}
    ranks = {rank["id"]: rank for cell in cells.values() for rank in cell["ranks"]}
    assert len(cells) == len(atlas["cells"]) == 241, "Missing or duplicate cell"
    assert len(ranks) == sum(len(c["ranks"]) for c in cells.values()) == 777, "Missing or duplicate rank"
    assert len({c["coord"] for c in cells.values()}) == len({tuple(c["xy"]) for c in cells.values()}) == len(cells)
    assert atlas["money"] == ["金币", "蝶粉", "画眉羽", "橡果", "蛛丝"]
    assert {r["id"] for r in ranks.values() if r["status"] == "现版"} == LIVE_IDS, "Legacy purchase IDs changed"
    assert {r["id"] for r in ranks.values() if not any(r["price"])} == {"start"}
    owner = {r["id"]: c["id"] for c in cells.values() for r in c["ranks"]}
    edges = set()
    for cell in cells.values():
        assert cell["branch"] in atlas["branches"] and 0 < cell["act"] < len(atlas["acts"]), cell["id"]
        assert cell["gate"] is None or cell["gate"] in ranks, cell["id"]
        for i, rank in enumerate(cell["ranks"]):
            rid = rank["id"]
            assert rank["name"] and rank["effect"], rid
            assert len(rank["price"]) == len(atlas["money"]) and all(type(x) is int and x >= 0 for x in rank["price"]), rid
            assert i == 0 or cell["ranks"][i - 1]["id"] in rank["all"], rid
            counted = rank["count"] or {"min": 0, "ids": []}
            assert 0 <= counted["min"] <= len(set(counted["ids"])), rid
            for dep in rank["all"] + rank["any"] + counted["ids"]:
                assert dep in ranks and dep != rid, (rid, dep)
                edges.add((owner[dep], cell["id"]))
    primary = {tuple(pair) for pair in atlas["primary"]}
    assert len(primary) == len(atlas["primary"]) == 240 and primary <= edges, "Invalid main route"
    assert set(atlas["primaryKind"]) == {"/".join(p) for p in primary}
    for key, path in atlas["paths"].items():
        pair = tuple(key.split("/"))
        assert pair in edges and path[0] == cells[pair[0]]["xy"] and path[-1] == cells[pair[1]]["xy"], key

    # Check reachability without pretending to simulate gathering or world actions.
    learned = {"start"}
    while True:
        before = len(learned)
        for cell in cells.values():
            if cell["gate"] and cell["gate"] not in learned or len(learned) - 1 < cell.get("stamps", 0):
                continue
            for rank in cell["ranks"]:
                if not set(rank["all"]) <= learned or rank["any"] and not learned.intersection(rank["any"]):
                    continue
                count = rank["count"]
                if not count or len(learned.intersection(count["ids"])) >= count["min"]:
                    learned.add(rank["id"])
        if len(learned) == before:
            break
    assert learned == ranks.keys(), f"Unreachable ranks: {ranks.keys() - learned}"


def render(atlas):
    # One rank per line keeps balance and prerequisite changes reviewable.
    def compact(value):
        return json.dumps(value, ensure_ascii=False, separators=(",", ": "))

    lines = ["{"]
    for key, value in atlas.items():
        if key != "cells":
            lines.append(f'  "{key}": {compact(value)},')
    lines.append('  "cells": [')
    for i, cell in enumerate(atlas["cells"]):
        lines.append("    {")
        for key, value in cell.items():
            if key != "ranks":
                lines.append(f'      "{key}": {compact(value)},')
        lines.append('      "ranks": [')
        lines.append(",\n".join(f'        {compact(rank)}' for rank in cell["ranks"]))
        lines.append("      ]")
        lines.append("    }" + ("," if i + 1 < len(atlas["cells"]) else ""))
    return "\n".join(lines + ["  ]", "}", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Validate the shipped game data without writing")
    parser.add_argument("--source", type=Path, help="An original design atlas HTML to import or compare")
    args = parser.parse_args()
    if args.check:
        shipped = json.loads(TARGET.read_text(encoding="utf-8"))
        validate(shipped)
    if args.source or not args.check:
        source = args.source.read_bytes() if args.source else subprocess.check_output(
            ["git", "show", f"{DESIGN_COMMIT}:{DESIGN_FILE}"], cwd=ROOT)
        atlas = import_atlas(source)
        validate(atlas)
        if args.check:
            if atlas != shipped:
                raise SystemExit("Shipped Four Gardens data differs from its design source")
        else:
            TARGET.write_text(render(atlas), encoding="utf-8")
    print("Four Gardens: 241 cells, 777 reachable ranks including the free starting point, 240 main routes.")


if __name__ == "__main__":
    main()
