#!/usr/bin/env python3
"""Restore AssetRipper-suffixed legacy animation names without changing GUIDs."""

from __future__ import annotations

import argparse
import re
from collections import defaultdict
from pathlib import Path


PROJECT = Path(__file__).resolve().parents[1]
ASSETS = PROJECT / "Assets"
CLIPS = ASSETS / "AnimationClip"
REPAIRED = CLIPS / "RecoveredNames"
EXPECTED_COUNT = 100


def match(pattern: str, text: str, source: Path) -> re.Match[str]:
	result = re.search(pattern, text, re.MULTILINE | re.DOTALL)
	if not result:
		raise SystemExit(f"could not parse {source}")
	return result


def clip_index() -> dict[str, tuple[Path, str, Path]]:
	result = {}
	for meta in CLIPS.rglob("*.anim.meta"):
		guid = match(r"^guid: (\w+)$", meta.read_text(), meta).group(1)
		asset = Path(str(meta)[:-5])
		name = match(r"^  m_Name: ([^\r\n]+)$", asset.read_text(), asset).group(1)
		if guid in result:
			raise SystemExit(f"duplicate animation GUID: {guid}")
		result[guid] = asset, name, meta
	return result


def expectations(clips: dict[str, tuple[Path, str, Path]]) -> dict[str, set[str]]:
	result: dict[str, set[str]] = defaultdict(set)

	def add(path: Path, expected: set[str]) -> None:
		guids = set(re.findall(r"guid: (\w+)", path.read_text())) & clips.keys()
		for guid in guids:
			result[guid].update(expected)

	for filename in (
		"maleEVA.prefab",
		"femaleEVA.prefab",
		"kerbalEVA_SlimSuitMale.prefab",
		"kerbalEVA_SlimSuitFemale.prefab",
		"kerbalEVA_RD_Exp.prefab",
		"kerbalEVA_RD_Future.prefab",
		"kerbalEVA_female_Exp.prefab",
		"kerbalEVA_female_Future.prefab",
	):
		path = ASSETS / "GameObject" / filename
		expected = set()
		for item in re.finditer(
			r"animationName: (\S+)\n\s+hasJpVariant: ([01])", path.read_text()
		):
			name, has_jetpack_variant = item.groups()
			expected.add(name)
			if has_jetpack_variant == "1":
				expected.add("jp_" + name)
		add(path, expected)

	crew_expected = set()
	for classname in (
		"GroundCrew",
		"Scientist",
		"Mechanic",
		"MechanicDriller",
		"MechanicHammer",
		"MechanicLugWrench",
		"MechanicScrew",
		"MechanicWrench",
		"MechanicWrenchEnglish",
	):
		path = ASSETS / "Scripts" / "Recovered" / f"{classname}.cs"
		initializer = match(
			r"crewAnimations\s*=\s*new string\[.*?\]\s*\{(.*?)\};",
			path.read_text(),
			path,
		).group(1)
		crew_expected.update(re.findall(r'"([^"]+)"', initializer))
	for scene in (ASSETS / "Scenery" / "KSC" / "Interiors3D").glob("*.unity"):
		add(scene, crew_expected)

	menu = ASSETS / "_Scenes" / "kspMainMenu.unity"
	# MenuRandomKerbalAnims is compiled into Assembly-CSharp, so AssetRipper's
	# generated source .meta GUID is not necessarily the scene's serialized
	# script GUID.  Its `idle`/`anims` payload is unique and survives both forms.
	block = match(
		r"^--- !u!114.*?^  idle: \S+\n  anims:\n(?:  - \S+\n)+.*?(?=^--- !u!)",
		menu.read_text(),
		menu,
	).group(0)
	add(menu, set(re.findall(r"^  (?:idle:|- )\s*(\S+)$", block, re.MULTILINE)))
	return result


def repair_candidates(
	clips: dict[str, tuple[Path, str, Path]], expected: dict[str, set[str]]
) -> dict[str, str]:
	result = {}
	for guid, wanted_names in expected.items():
		current = clips[guid][1]
		matches = [
			wanted
			for wanted in wanted_names
			if re.fullmatch(re.escape(wanted) + r"_\d+", current)
		]
		if matches:
			result[guid] = max(matches, key=len)
	return result


def check() -> None:
	clips = clip_index()
	expected = expectations(clips)
	candidates = repair_candidates(clips, expected)
	fixed = list(REPAIRED.rglob("*.anim")) if REPAIRED.exists() else []
	modern = [
		guid for guid, wanted in expected.items()
		if clips[guid][1] in wanted and clips[guid][0].stem != clips[guid][1]
	]

	if not fixed and not candidates and len(modern) == EXPECTED_COUNT:
		print(
			f"verified {EXPECTED_COUNT} AssetRipper 1.3.14 animation names; "
			"serialized names are already correct and GUIDs are preserved"
		)
		return

	if not fixed and len(candidates) == EXPECTED_COUNT:
		raise SystemExit(
			f"{EXPECTED_COUNT} recovered animation names require repair; rerun with --apply"
		)
	if len(fixed) != EXPECTED_COUNT:
		raise SystemExit(
			f"expected {EXPECTED_COUNT} repaired clips, found {len(fixed)} in {REPAIRED}"
		)
	if candidates:
		raise SystemExit(f"{len(candidates)} recovered animation names still require repair")

	guids = set()
	for asset in fixed:
		name = match(r"^  m_Name: ([^\r\n]+)$", asset.read_text(), asset).group(1)
		if name != asset.stem:
			raise SystemExit(f"clip name does not match filename: {asset}")
		meta = Path(str(asset) + ".meta")
		guid = match(r"^guid: (\w+)$", meta.read_text(), meta).group(1)
		if guid in guids or guid not in expected or name not in expected[guid]:
			raise SystemExit(f"invalid repaired clip or GUID: {asset}")
		guids.add(guid)
	print(f"verified {len(fixed)} repaired animation clips; names and GUIDs are valid")


def apply() -> None:
	if REPAIRED.exists():
		check()
		return

	clips = clip_index()
	targets = repair_candidates(clips, expectations(clips))
	if not targets:
		check()
		return
	if len(targets) != EXPECTED_COUNT:
		raise SystemExit(
			f"expected {EXPECTED_COUNT} derived repairs, found {len(targets)}; no files changed"
		)

	lanes: dict[str, int] = defaultdict(int)
	plan = []
	for guid in sorted(targets, key=lambda item: (targets[item], clips[item][1])):
		source, current, source_meta = clips[guid]
		wanted = targets[guid]
		lane = lanes[wanted]
		lanes[wanted] += 1
		destination = REPAIRED / str(lane) / f"{wanted}.anim"
		destination_meta = Path(str(destination) + ".meta")
		if destination.exists() or destination_meta.exists():
			raise SystemExit(f"destination already exists; no files changed: {destination}")
		plan.append((source, source_meta, destination, destination_meta, current, wanted))

	for source, source_meta, destination, destination_meta, current, wanted in plan:
		destination.parent.mkdir(parents=True, exist_ok=True)
		source.rename(destination)
		source_meta.rename(destination_meta)
		text = destination.read_text()
		old = f"  m_Name: {current}"
		if text.count(old) != 1:
			raise SystemExit(f"unexpected clip payload after move: {destination}")
		destination.write_text(text.replace(old, f"  m_Name: {wanted}", 1))

	check()


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--apply", action="store_true", help="rename the derived clip set")
	args = parser.parse_args()
	apply() if args.apply else check()


if __name__ == "__main__":
	main()
