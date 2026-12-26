"""Manifest and file ownership for the Web opening and its on-demand close-ups."""

from dataclasses import replace
import re

from partition_novel_pack import VISIT_MESHES, visit_detail_owner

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


# Older partial exports put four generated scenes in opening even though
# their public .tscn remaps and scene partners belong to later visits.
# Derive the generated names from those remaps, never from a filename hash.
VISIT_SCENES = {
    "bera_at_nessas": "novel_greyfen_bera",
    "tor_feeds_the_chain": "novel_greyfen_tor",
    "tor_lets_go_of_the_chain": "novel_greyfen_tor",
    "elna_beside_harls_grave": "novel_greyfen_elna",
}


def geometry_groups(archives):
    """Keep the codec dictionary stable when visit meshes change pack owners.

    The encoder counts identical arrays across groups to build its prefix.
    A new grouping shifts offsets in unrelated actors and invalidates their
    HTTP cache. Use the original opening group for dictionary selection only.
    The assembler supplies sorted owners and emits the actual visit archives
    separately. Textures and scene remaps do not contribute geometry.
    """
    pending = []
    for key, archive in archives:
        if key.startswith("novel_"):
            moved = [e for e in archive.entries
                     if e.path.startswith(GREYFEN) and e.path[len(GREYFEN):] in VISIT_MESHES]
            if moved:
                pending.extend(moved)
                paths = {e.path for e in moved}
                archive = replace(archive, entries=tuple(e for e in archive.entries if e.path not in paths))
        elif key == "opening" and pending:
            archive = replace(archive, entries=archive.entries + tuple(pending))
            pending.clear()
        yield key, archive
    if pending:
        raise ValueError("Missing opening group after visit archives")


class VisitDetails:
    """Move existing entries intact before computing the shared codec basis."""

    def __init__(self, runtime, opening, archive):
        packs = runtime["packs"]
        self.moves = {}
        entries = {e.path: e for e in opening.entries}
        for path in sorted(entries):
            owner = visit_detail_owner(path)
            if owner:
                self.moves[path] = owner
        if not self.moves:
            return
        # A fresh departure can play the prologue before entering the road.
        # Its shared mare is guaranteed by the existing square dependency.
        if "novel_greyfen_square" not in packs["novel_prologue"]["dependencies"]:
            raise ValueError("The prologue needs the square's mare")
        for owner in sorted(set(self.moves.values())):
            if owner in runtime["startup_dependencies"] or "opening" not in packs[owner]["dependencies"]:
                raise ValueError("Not a deferred visit pack: " + owner)
            members = {e.path: e for e in archive(owner).entries}
            for stem, expected in VISIT_SCENES.items():
                if owner != expected:
                    continue
                remap = members[GREYFEN + stem + ".tscn.remap"]
                found = re.search(rb'(?m)^path="res://(\.godot/exported/[^"]+\.scn)"', remap.payload)
                if not found:
                    raise ValueError("Missing visit remap: " + stem)
                path = found[1].decode()
                if not path.endswith("-" + stem + ".scn") or (path in entries) == (path in members):
                    raise ValueError("Invalid visit scene ownership: " + stem)
                if path in entries:
                    self.moves[path] = owner
        self.additions = {}
        for path, owner in sorted(self.moves.items()):
            self.additions.setdefault(owner, []).append(entries[path])
            if path.startswith(".godot/"):
                continue
            url = "res://" + path
            old = packs["opening"]["contents"]
            if url in old:
                old.remove(url)
            contents = packs[owner]["contents"]
            if url not in contents:
                contents.append(url)
            for key in ("actor_resource_owners", "community_resource_owners"):
                if url in runtime.get(key, {}):
                    runtime[key][url] = owner

    def apply(self, key, archive):
        if not self.moves:
            return archive
        if key == "opening":
            kept = tuple(e for e in archive.entries if e.path not in self.moves)
            if len(kept) + len(self.moves) != len(archive.entries):
                raise ValueError("Opening inventory changed during visit split")
            return replace(archive, entries=kept)
        if key not in self.additions:
            return archive
        if any(e.path in self.moves for e in archive.entries):
            raise ValueError("Duplicate visit detail in " + key)
        return replace(archive, entries=archive.entries + tuple(self.additions[key]))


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
