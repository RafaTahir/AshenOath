"""Check the same private visit ownership on native exports and Web rebuilds."""

from dataclasses import dataclass
from unittest import TestCase

from delivery_layout import GREYFEN, VisitDetails, geometry_groups
from partition_novel_pack import presentation_owner


@dataclass(frozen=True)
class Entry:
    path: str
    payload: bytes = b"payload"


@dataclass(frozen=True)
class Archive:
    entries: tuple


class VisitPackTests(TestCase):
    def setUp(self):
        self.owner = "novel_greyfen_bera"
        self.bread = Entry(GREYFEN + "bera_bread_bundle.res")
        self.shared = Entry(GREYFEN + "gate_carter.res")
        self.scene = Entry(".godot/exported/01/export-1-bera_at_nessas.scn")
        self.remap = Entry(GREYFEN + "bera_at_nessas.tscn.remap",
                           f'path="res://{self.scene.path}"'.encode())
        self.opening = Archive((self.shared, self.scene, self.bread))
        self.bera = Archive((self.remap,))
        self.runtime = {
            "startup_dependencies": ["opening"],
            "packs": {
                "opening": {"contents": ["res://" + self.bread.path]},
                self.owner: {"dependencies": ["opening"], "contents": []},
                "novel_prologue": {"dependencies": ["opening", "novel_greyfen_square"]},
            },
        }

    def split(self):
        return VisitDetails(self.runtime, self.opening, {self.owner: self.bera}.__getitem__)

    def test_only_visit_private_art_moves(self):
        digest = "a" * 64 + ".res"
        portraits = "assets/narrative_props/portrait_maps/"
        for name in ("sella", "oren"):
            self.assertEqual(presentation_owner(portraits + name + "/" + digest), "novel_prologue")
        self.assertEqual(presentation_owner(portraits + "bera/" + digest), self.owner)
        self.assertEqual(presentation_owner(GREYFEN + "tor_costume/map_" + digest), "novel_greyfen_tor")
        self.assertEqual(presentation_owner(GREYFEN + "elna_fallen_leaf.res"), "novel_greyfen_elna")
        self.assertEqual(presentation_owner(GREYFEN + "brams_mare_parted_foreleg.res"), "novel_greyfen_square")
        for path in (self.shared.path, portraits + "siv/" + digest, portraits + "sella/shared.res",
                     GREYFEN + "siv_water_pails.res", GREYFEN + "shrine_wrist_girl.res",
                     GREYFEN + "bera_three_marks.res", GREYFEN + "oren_bench_coat_open.res"):
            self.assertIsNone(presentation_owner(path))

    def test_exact_remap_payloads_one_owner_and_rebuild(self):
        split = self.split()
        first = split.apply("opening", self.opening)
        late = split.apply(self.owner, self.bera)
        self.assertEqual(first.entries, (self.shared,))
        self.assertCountEqual(late.entries, [self.remap, self.scene, self.bread])
        self.assertEqual(self.runtime["packs"]["opening"]["contents"], [])
        self.assertEqual(self.runtime["packs"][self.owner]["contents"], ["res://" + self.bread.path])
        again = VisitDetails(self.runtime, first, self.fail)
        self.assertIs(again.apply(self.owner, late), late)
        self.assertIs(again.apply("opening", first), first)

    def test_codec_prefix_groups_survive_migration_and_later_rebuilds(self):
        split = self.split()
        original = [(self.owner, self.bera), ("opening", self.opening)]
        def geometry_inputs(archives):
            return {k: [e for e in a.entries if e.path.endswith(".res")]
                    for k, a in geometry_groups(archives)}
        migrated = [(k, split.apply(k, a)) for k, a in original]
        self.assertEqual(geometry_inputs(original), geometry_inputs(migrated))
        self.assertIn(self.bread, migrated[0][1].entries)
        self.assertNotIn(self.bread, migrated[1][1].entries)
        with self.assertRaises(ValueError):
            list(geometry_groups(reversed(migrated)))

    def test_incomplete_or_conflicting_package_fails(self):
        split = self.split()
        with self.assertRaises(ValueError):
            split.apply(self.owner, Archive((self.remap, self.bread)))
        self.bera = Archive((self.remap, self.scene))
        with self.assertRaises(ValueError):
            self.split()
        self.bera = Archive((Entry(self.remap.path, b"invalid"),))
        with self.assertRaises(ValueError):
            self.split()
        self.runtime["packs"]["novel_prologue"]["dependencies"] = ["opening"]
        with self.assertRaises(ValueError):
            self.split()
