"""Prepare an isolated boundary for the rendered milestone driver.

For example, from the project directory on Linux:

    python3 tools/tests/prepare_novel_milestone.py black_dog_relocated /tmp/guardian-replay
    XDG_DATA_HOME=/tmp/guardian-replay/user ASHEN_NOVEL_EVIDENCE=/tmp/guardian-replay \
        godot --path . --script res://tools/tests/verify_novel_milestone.gd
"""
import argparse
import json
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "tools"))
from prepare_community_acceptance_seeds import build_seed
from run_full_campaign_acceptance import chapter_ids

CASES = {
    "willow_frame": ("lantern_crossing", "wychwood", "main_teeth_in_rain", "fight_bog_wretch", [7.1, 1, -2.4]),
    # Continue at the last station in either released representation of the cemetery.
    "willow_graves_greyfen": ("lantern_crossing", "greyfen", "main_teeth_in_rain", "fight_bog_wretch", [-1.1, 1, -5.3]),
    "willow_graves_legacy": ("lantern_crossing", "cemetery", "main_teeth_in_rain", "fight_bog_wretch", [-1.8, 1, 10.1]),
    "siv_crossing": ("seeded_departure_ferry", "lantern_reach", "main_hart_remembers", "hear_testimony", [0.4, 1, 2.5]),
    "tor_wrist": ("lantern_crossing", "old_mill", "main_ash_at_the_mill", "mill_encounter", [2.7, 1, 7.3]),
    "seals": ("hearth_distributed", "record_hall", "main_blood_under_stone", "recover_ledger", [-3.4, 1, 6.6]),
    "dry_floor": ("hearth_distributed", "hearthward", "main_house_many_names", "reach_hearthward", [3.5, 1, 4.6]),
    # Begin on the clear southwest approach to the living Hart. The player
    # still has to use the Hart, ask for the road, and earn every memory beat.
    "old_gate_memory": ("seeded_departure_ferry", "hart_glade", "main_hart_remembers", "enter_glade", [-0.742462, 1, -8.257538]),
    "omitted_return": ("hearth_distributed", "hearthward", "main_house_many_names", "reach_hearthward", [-1.3, 1, 6.6]),
    "spring_open_road": ("seeded_departure_ferry", "hearthward", "main_hart_remembers", "enter_glade", [-2.8, 1, 8.8]),
}


GUARDIAN_CASES = ("relocated", "supervised", "killed", "legacy_spared", "legacy_hidden", "legacy_killed", "legacy_conflict")
for guardian_case in GUARDIAN_CASES:
    CASES["black_dog_" + guardian_case] = ("lantern_crossing", "greyfen", "main_teeth_in_rain",
                                           "fight_bog_wretch", [10.9, 1, -12.0])


def prepare_guardian_report(case, flags, quests, objectives):
    quest = "side_black_dog"
    flags.update(black_dog_sheepfold_inspected=True, black_dog_bandit_camp_inspected=True,
                 black_dog_bandits_resolved=True)
    quests["unlocked"][quest] = True
    if case.startswith("legacy_"):
        # Records before guardian_plan cannot locate a spared or hidden guardian.
        # Mixed saves retain their explicit plan alongside the older description.
        flags["black_dog_fate"] = "hidden" if case == "legacy_conflict" else case.removeprefix("legacy_")
        if case == "legacy_conflict":
            flags["guardian_plan"] = "supervised"
        quests["completed"][quest] = True
        quests["completed_objectives"][quest] = {row["id"]: True for row in objectives}
    else:
        quests["active"][quest] = {"objectives": [dict(row, done=row["id"] == "find_dog") for row in objectives]}
        quests["completed_objectives"][quest] = {"find_dog": True}


def prepare(case, output):
    source, sector, chapter, objective, position = CASES[case]
    payload, _ = build_seed(source)
    atlas = json.loads((PROJECT / "world_sector_manifest.json").read_text("utf8"))
    definitions = json.loads((PROJECT / "data/quests.json").read_text("utf8"))
    x, z = atlas["sectors"][sector]["coordinate"]
    payload.update(zone=sector, world_sector=sector, player_position=position,
                   world_position=[position[0] + 48*x, position[1], position[2] + 40*z],
                   journey_id="synthetic-novel-" + case)
    order = chapter_ids(True)
    index = order.index(chapter)
    quests = payload["quests"]
    quests.update(active={chapter: {"objectives": [dict(row, done=row["id"] == objective)
                  for row in definitions[chapter]["objectives"]]}}, completed=dict.fromkeys(order[:index], True),
                  unlocked=dict.fromkeys(order[:index+1], True), tracked_quest_id=chapter, tracker_context_zone=sector)
    quests["completed_objectives"] = {key: value for key, value in quests["completed_objectives"].items()
                                      if key in quests["completed"]}
    flags = payload["story_state"]["flags"]
    flags.update(novel_edition=1, novel_prologue_closed=True)
    if case.startswith("black_dog_"):
        prepare_guardian_report(case.removeprefix("black_dog_"), flags, quests, definitions["side_black_dog"]["objectives"])
    if case in ("willow_graves_greyfen", "willow_graves_legacy"):
        flags["novel_step_willow_frame"] = 4
    if case == "siv_crossing":
        flags.update(final_covenant="open_road", covenant_ritual_started=True, covenant_ritual_step=3,
                     open_road_households=["water_carrier","quality_sweeper"], open_road_named_roster=[],
                     open_road_protection_dismantled=True, territorial_protection_active=False,
                     hart_complete_account_access=False, human_records_preserved=True,
                     open_road_relocation_started=True)
        payload["quests"].setdefault("world_flags",{})["ending"]="depart"
    if case == "spring_open_road":
        # The released codec requires the whole evacuation chain on a finished departure.
        flags.update(final_covenant="open_road", final_choice_completed=True, covenant_ritual_step=3,
                     open_road_households=["water_carrier","quality_sweeper"], open_road_named_roster=[],
                     open_road_protection_dismantled=True, territorial_protection_active=False,
                     hart_complete_account_access=False, human_records_preserved=True,
                     open_road_relocation_started=True, open_road_player_crossed=True,
                     open_road_route_crossed=True, open_road_crossing_progress=1.0,
                     open_road_route_delivered=True, open_road_relocation_completed=True,
                     novel_departure_legs=3, novel_departure_handover=True)
        quests["active"] = {}
        quests["completed"][chapter] = True
        quests["tracked_quest_id"] = ""
        quests["completed_objectives"][chapter] = {row["id"]: True for row in definitions[chapter]["objectives"] if not row.get("optional")}
    payload["acceptance_fixture"] = {"synthetic": True, "case": case, "proof": "boundary only"}
    output.mkdir(parents=True, exist_ok=False)
    data_directory = "godot" if sys.platform.startswith("linux") else "Godot"
    save_dir = output / "user" / data_directory / "app_userdata/Ashen Oath- The Road Between Crowns"
    save_dir.mkdir(parents=True)
    (save_dir / "ashen_oath_save.json").write_text(json.dumps(payload), encoding="utf8")
    (output / "scene.txt").write_text(case, encoding="utf8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=CASES)
    parser.add_argument("new_evidence_directory", type=Path)
    args = parser.parse_args()
    prepare(args.case, args.new_evidence_directory)
