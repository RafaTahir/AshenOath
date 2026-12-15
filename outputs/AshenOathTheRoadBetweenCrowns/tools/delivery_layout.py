"""Manifest and file ownership for the Web opening and its on-demand close-ups."""

from dataclasses import replace
import re

CLOSEUPS = "novel_greyfen_closeups"
WILDLIFE = ("actor_m15", "actor_m13")
GREYFEN = "assets/narrative_props/greyfen/"
# The feed bill is shared by the returning window scene and the bedside
# scene. The latter uses this same owner rather than a second copy.
CLOSEUP_FILES = frozenset(
    GREYFEN + p
    for p in (
        "harl_warms_elnas_shoes.tscn",
        "harl_warms_elnas_shoes.res",
        "harl_warms_elnas_shoes_left.res",
        "harl_warms_elnas_shoes_right.res",
        "harl_warms_elnas_shoes_stone.res",
        "rook_offers_the_loaf.tscn",
        "rook_loaf_handoff.scn",
        "rook_hands_over_the_road_rope.tscn",
        "rooks_short_road_coil.res",
        "pell_at_the_fold_window.tscn",
        "pell_shows_the_window.res",
        "pell_feed_bill.tscn",
        "pell_feed_bill.res",
    )
) | {"assets/characters/kaels_bakery_boot.res"}


class Layout:
    def __init__(self, wardrobe_references):
        self.files = {CLOSEUPS: {}, "actor_shared": {}}
        self.wardrobe = frozenset(wardrobe_references)
        self.owners = {}
        self.remaps = set()

    def take(self, owner, archive):
        entries = {e.path: e for e in archive.entries}
        for entry in archive.entries:
            path = entry.path
            logical = path.removesuffix(".remap")
            if path.startswith(".godot/exported/") and path.endswith("-pell_feed_bill.scn"):
                # The legacy export split this particular remap and its target
                # across two packs. Collect the target even if seen first.
                target = CLOSEUPS
            elif logical in CLOSEUP_FILES:
                target = CLOSEUPS
            elif path in self.wardrobe:
                target = "actor_shared"
                logical = path.removesuffix(".import")
            else:
                continue
            group = self.files[target]
            selected = [path]
            if path.endswith(".remap"):
                remap = re.search(rb'(?m)^path="res://([^"]+)"', entry.payload)
                if not remap:
                    raise ValueError("Missing scene remap: " + path)
                child = remap[1].decode()
                self.remaps.add(child)
                if child in entries:
                    selected.append(child)
            for key in selected:
                if key in group and key not in entries:
                    continue
                value = entries.pop(key)
                if key in group and group[key] != value:
                    raise ValueError("Different content under the same path: " + key)
                group[key] = value
            if not logical.startswith(".godot/"):
                self.owners["res://" + logical] = target
        return replace(archive, entries=tuple(entries.values()))

    def emit(self, template, shared):
        expected = {"res://" + p for p in CLOSEUP_FILES}
        moved = {p for p, o in self.owners.items() if o == CLOSEUPS}
        if expected != moved:
            raise ValueError(f"Close-up inventory mismatch: {expected ^ moved}")
        if not self.remaps.issubset(self.files[CLOSEUPS]):
            raise ValueError("Unresolved close-up remap")
        if self.wardrobe != self.files["actor_shared"].keys():
            raise ValueError("Costume base missing")

        def additions(k):
            return tuple(x for _, x in sorted(self.files[k].items()))

        return {
            CLOSEUPS: replace(template, entries=additions(CLOSEUPS)),
            "actor_shared": replace(shared, entries=shared.entries + additions("actor_shared")),
        }

    def publish(self, runtime):
        packs = runtime["packs"]
        runtime["pack_presets"][CLOSEUPS] = "Runtime Pack " + CLOSEUPS
        packs[CLOSEUPS] = dict(
            id=CLOSEUPS,
            filename=CLOSEUPS + ".pck",
            entry_scene="",
            status="streamed_web_candidate",
            required_at_startup=False,
            preload_priority=15,
            dependencies=["base", "opening"],
            contents=[],
            candidate_artifact=CLOSEUPS + ".pck",
        )
        for row in packs.values():
            if "contents" in row:
                row["contents"] = [p for p in row["contents"] if p not in self.owners]
        for path, owner in sorted(self.owners.items()):
            packs[owner]["contents"].append(path)
            for key in ["actor_resource_owners", "community_resource_owners"]:
                if path in runtime[key]:
                    runtime[key][path] = owner
        for k in WILDLIFE:
            if k in runtime["startup_dependencies"]:
                runtime["startup_dependencies"].remove(k)
            if k not in runtime["zone_dependencies"]["greyfen"]:
                raise ValueError("Missing wildlife in Greyfen")
        for values in (
            runtime["zone_dependencies"]["greyfen"],
            packs["novel_greyfen_pell"]["dependencies"],
        ):
            if CLOSEUPS not in values:
                values.append(CLOSEUPS)
