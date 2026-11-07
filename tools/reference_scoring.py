#!/usr/bin/env python3
"""Reference oracle for the Risk & Reckon score pipeline (spec/RULES.md section 4).
Validates tests/scoring_cases.json against data/*.json. Run from the repo root:
    python3 tools/reference_scoring.py
Exit code 0 = all cases consistent with the rules. This is NOT the game code;
the game implementation lives in core/ (Lua) and must match these results.
"""
import json, math, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
cards = {c["id"]: c for c in json.loads((ROOT / "data/cards.json").read_text())["cards"]}
full_cfg = json.loads((ROOT / "data/config.json").read_text())
cfg = full_cfg["battle"]
RAMP = {int(k): v for k, v in full_cfg["closenessRamp"].items() if not k.startswith("_")}

def load_table(table):
    out = []
    for entry in table:
        if isinstance(entry, str):
            entry = {"id": entry}
        out.append({"def": cards[entry["id"]], "chipBonus": entry.get("chipBonus", 0)})
    return out

def counted(table, limit):
    """Soft total. Returns (total, number_of_aces_counted_as_11)."""
    fixed = sum(c["def"]["value"] for c in table if c["def"]["id"] != "ace")
    aces = sum(1 for c in table if c["def"]["id"] == "ace")
    total = fixed + aces          # every Ace as 1
    elevens = 0
    while elevens < aces and total + 10 <= limit:
        total += 10
        elevens += 1
    return total, elevens

def compute(table_ids, relics, limit=None):
    limit = limit if limit is not None else cfg["bustLimit"]
    table = load_table(table_ids)
    total, elevens = counted(table, limit)
    chips, add_mult, mul_mult = 0, 0, 1.0
    ace_left = elevens
    for c in table:
        d = c["def"]
        if d["id"] == "ace":
            if ace_left > 0:
                chips += 11; ace_left -= 1
            else:
                chips += 1
        else:
            chips += d["chips"]
        chips += c["chipBonus"]
        add_mult += d["addMult"]
        mul_mult *= d["mulMult"]
    perfect_mult = cfg["perfectMult"]
    if "extended_limit" in relics:
        perfect_mult = 2
    perfect = (total == cfg["perfectValue"])
    ranks = [c["def"]["rank"] for c in table if c["def"]["rank"] is not None]
    if "lucky_seven" in relics and any(
            (c["def"]["id"] != "ace" and c["def"]["value"] == 7) for c in table):
        add_mult += 1
    if "pair_power" in relics and len(ranks) != len(set(ranks)):
        chips += 15
    if perfect:
        mul_mult *= perfect_mult
    elif "underdog_badge" in relics and total <= 15:
        mul_mult *= 2.5
    elif total in RAMP:
        mul_mult *= RAMP[total]
    mult_total = 1 + add_mult
    damage = math.floor(chips * mult_total * mul_mult + 1e-9)
    return {"totalValue": total, "chips": chips, "addMult": mult_total, "mulMult": mul_mult,
            "perfect": perfect, "damage": damage, "block": total // cfg["guardDivisor"]}

def bust_chance(table_value, limit, pile_ids):
    bust = 0
    for cid in pile_ids:
        d = cards[cid]
        v = d["valueAlt"] if d["id"] == "ace" else d["value"]   # Ace counts 1 when it would bust
        if table_value + v > limit:
            bust += 1
    return bust / len(pile_ids)

def main():
    data = json.loads((ROOT / "tests/scoring_cases.json").read_text())
    failed = 0
    for case in data["cases"]:
        got = compute(case["table"], case.get("relics", []), case.get("bustLimit"))
        for key, want in case["expect"].items():
            if got[key] != want:
                failed += 1
                print(f"FAIL {case['name']}: {key} expected {want}, got {got[key]}")
    for case in data["bustChanceCases"]:
        got = bust_chance(case["tableValue"], case["bustLimit"], case["drawPile"])
        if abs(got - case["expectBustChance"]) > 1e-9:
            failed += 1
            print(f"FAIL {case['name']}: expected {case['expectBustChance']}, got {got}")
    total = len(data["cases"]) + len(data["bustChanceCases"])
    print(f"{total - failed}/{total} checks passed (battleFlowCases are verified by the Lua test suite)")
    sys.exit(1 if failed else 0)

if __name__ == "__main__":
    main()
