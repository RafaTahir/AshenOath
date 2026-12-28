"""Verify the isolated Web startup overlay cannot rewrite unrelated settings."""
import re
import struct
import tempfile
import unittest
from pathlib import Path

from compact_runtime_packs import PckArchive, PckEntry
from grounded_delivery import GroundedDelta, WEB_SCENE, WEB_SETTING, _check_web_entry, _settings


def encode(text):
    data = text.encode()
    return struct.pack("<II", 4, len(data)) + data + b"\0" * (-len(data) % 4)


def config(**values):
    buf = bytearray(b"ECFG" + struct.pack("<I", len(values)))
    for key, value in values.items():
        for part in (key.encode(), value):
            buf += struct.pack("<I", len(part)) + part
    return bytes(buf)


class WebEntryTests(unittest.TestCase):
    def setUp(self):
        self.settings = {
            "application/run/main_scene": encode("res://scenes/main.tscn"),
            "input/guard": b"\1\2\3\4",
        }
        self.before = config(**self.settings)
        self.after = {**self.settings, WEB_SETTING: encode("res://" + WEB_SCENE)}

    def test_web_only(self):
        _check_web_entry(self.before, config(**self.after))
        _check_web_entry(config(**self.after), config(**self.after))

    def test_cannot_replace_action_or_entry(self):
        for key in self.after:
            changed = dict(self.after)
            changed[key] = encode("res://other")
            with self.subTest(key=key), self.assertRaises(ValueError):
                _check_web_entry(self.before, config(**changed))

    def test_only_root_settings_change(self):
        project = Path(__file__).resolve().parents[1]
        runtime = {"packs": {"base": {}, "joinery": {}, "actor_c01": {}}}
        with tempfile.TemporaryDirectory(dir=project.parents[2]) as tmp:
            delta = GroundedDelta(project, Path(tmp), None, [], set(), runtime, None)
            delta.add("project.binary", "base", config(**self.after), False)
            child = PckEntry("project.binary", b"", b"separate export", b"")
            other = PckArchive(b"", (child,))
            self.assertEqual(delta.apply("actor_c01", other), other)
            self.assertNotIn("project.binary", delta.seen)
            base = PckArchive(b"", (child.with_payload(self.before),))
            self.assertEqual(delta.apply("base", base).entries[0].payload, config(**self.after))
            self.assertEqual(delta.apply("actor_c01", other), other)
            delta.finish(Path(tmp))

    def test_grouped_scripts_are_already_in_game_preload_tree(self):
        """Avoid turning optional features into opening work."""
        project = Path(__file__).resolve().parents[1]
        dependency = re.compile(
            r'(?:^\s*extends\s+|\bpreload\(\s*)'
            r'["\x27]res://(scripts/[^"\x27]+\.gd)["\x27]', re.M
        )
        required = set()
        pending = ["scripts/game.gd"]
        while pending:
            path = pending.pop()
            if path in required:
                continue
            required.add(path)
            source = (project / path).read_text(encoding="utf-8")
            pending.extend(dependency.findall(re.sub(r"#.*", "", source)))

        loader = (project / "scripts/core/web_main_scene.gd").read_text(encoding="utf-8")
        grouped = re.findall(r'preload\("res://([^"]+)"\)', loader)
        self.assertIn("scripts/game.gd", grouped)
        self.assertEqual(len(grouped), len(set(grouped)))
        self.assertEqual(set(grouped) - required, set())

    def test_missing_or_truncated(self):
        with self.assertRaises(ValueError):
            _check_web_entry(self.before, self.before)
        with self.assertRaises(ValueError):
            _settings(self.before[:-1])


if __name__ == "__main__":
    unittest.main()
