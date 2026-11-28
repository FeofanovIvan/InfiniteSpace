#!/usr/bin/env python3
"""Verify localized comic and rebus resources inside Godot 4.7 APK/PCK exports."""

import argparse
import json
import re
import struct
import zipfile
from pathlib import Path


COMIC = "mika_motion_comic"
LANGUAGES = ("ru", "en", "pt_BR", "es", "fr", "de")
PAGE_COUNTS = (7, 4, 4, 5, 4, 4, 4, 3)


class Export:
    def __init__(self, path):
        self.path = path
        self.zip = None
        self.pack = None
        if zipfile.is_zipfile(path):
            self.zip = zipfile.ZipFile(path)
            self.entries = {
                info.filename.removeprefix("assets/"): info
                for info in self.zip.infolist()
                if info.filename.startswith("assets/")
            }
        else:
            self.pack = path.open("rb")
            magic, version, _, _, _, flags, base, directory = struct.unpack(
                "<4sIIIIIQQ", self.pack.read(40)
            )
            if magic != b"GDPC" or version != 4 or flags & 1:
                raise ValueError("Expected an unencrypted Godot 4.7 resource pack")
            self.pack.seek(directory)
            count, = struct.unpack("<I", self.pack.read(4))
            self.entries = {}
            for _ in range(count):
                length, = struct.unpack("<I", self.pack.read(4))
                name = self.pack.read(length).rstrip(b"\0").decode()
                offset, size, _, _ = struct.unpack("<QQ16sI", self.pack.read(36))
                self.entries[name] = (base + offset, size)

    def read(self, path):
        entry = self.entries[path]
        if self.zip is not None:
            return self.zip.read(entry)
        offset, size = entry
        self.pack.seek(offset)
        return self.pack.read(size)

    def json(self, path):
        return json.loads(self.read(path).rstrip(b"\0"))

    def has_resource(self, path):
        path = path.removeprefix("res://")
        for suffix in (".import", ".remap"):
            remap = path + suffix
            if remap not in self.entries:
                continue
            candidates = re.findall(rb'^path(?:\.\w+)?="res://([^"]+)"', self.read(remap), re.M)
            return any(candidate.decode() in self.entries for candidate in candidates)
        return path in self.entries


def verify_page(pack, page, language, index):
    page_id = page["id"]
    timeline = "ch08_finale" if page_id in ("ch08_p02", "ch08_final") else page_id
    manifest_path = f"{COMIC}/ch{page['chapter']:02d}_timeline/{language}/{timeline}.json"
    manifest = pack.json(manifest_path)
    cues = manifest["lines"] if timeline == page_id else [manifest["pages"][page_id.upper()]]
    overlay_rows = index[page_id][language]
    problems = []
    resources = {page["overlays"][language]}
    if not page["blank_base"]:
        resources.add(page["base_path"])
    for cue in cues:
        audio = cue.get("audio_path")
        if audio:
            resources.add(audio)
        if cue.get("transition_sfx_path"):
            resources.add(cue["transition_sfx_path"])
        line = cue.get("line_id", page_id.upper() + "_L001")
        if line not in overlay_rows:
            problems.append(f"missing adaptive mapping {line}")
    for row in overlay_rows.values():
        if row.get("texture"):
            resources.add(row["texture"])
        resources.update(extra["texture"] for extra in row.get("extras", []))
    problems.extend(f"missing {path}" for path in sorted(resources) if not pack.has_resource(path))
    return len(cues), problems


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    args = parser.parse_args()
    pack = Export(args.export)
    catalog = pack.json(f"{COMIC}/data/comic_catalog.json")
    index = pack.json(f"{COMIC}/adaptive_pilot/index.json")["pages"]
    pages = catalog["pages"]
    assert tuple(sum(page["chapter"] == chapter for page in pages) for chapter in range(1, 9)) == PAGE_COUNTS
    failures = 0
    print("| Страница | " + " | ".join(LANGUAGES) + " |")
    print("| --- | " + " | ".join("---" for _ in LANGUAGES) + " |")
    details = []
    for page in pages:
        cells = []
        for language in LANGUAGES:
            try:
                cues, problems = verify_page(pack, page, language, index)
            except (KeyError, ValueError) as error:
                cues, problems = 0, [str(error)]
            failures += bool(problems)
            cells.append("FAIL" if problems else str(cues))
            details.extend(f"{page['id']}/{language}: {problem}" for problem in problems)
        print(f"| {page['id']} | " + " | ".join(cells) + " |")
    for path in (
        f"{COMIC}/ch08_timeline/ch08_finale_panels.json",
        "planet_hub/games/space_rebus/data/crossroads_test_v1.json",
        "planet_hub/games/space_rebus/scenes/CrossroadsRebusTestV1.tscn",
        "planet_hub/game_stories/planet_game_stories_v1.json",
        "planet_hub/games/neural_math/audio/ui/correct.wav",
    ):
        if not pack.has_resource(path):
            failures += 1
            details.append(f"missing runtime resource {path}")
    print()
    print(f"Pages: {len(pages)}. Combinations: {len(pages) * len(LANGUAGES)}. Failures: {failures}.")
    for detail in details:
        print(detail)
    router_path = "audio/education_voice/router.json"
    if router_path in pack.entries:
        router = pack.json(router_path)
        speech_paths = [
            entry["asset_path"]
            for route in router["routes"].values()
            for entry in route["files"].values()
            if entry["status"] in ("new_ready", "original_reference")
        ]
        missing_speech = [path for path in speech_paths if not pack.has_resource(path)]
        print()
        print(f"Education routes: {len(router['games'])} games, {len(speech_paths)} recorded combinations.")
        print(f"Education resources missing: {len(missing_speech)}.")
        for path in sorted(set(missing_speech)):
            print(f"missing education resource {path}")
        failures += len(missing_speech) + int(len(speech_paths) != 2274)
    return bool(failures)


if __name__ == "__main__":
    raise SystemExit(main())
