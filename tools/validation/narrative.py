"""Static anti-AI narrative, pixel-UI cadence, and character voice gate."""

from collections import defaultdict
from pathlib import Path
import re
import subprocess

MAX_MAIN_CHARS = 36
MAX_MAIN_NEWLINES = 1
MONOTONE_LONG_CHARS = 28
MONOTONE_RUN_LIMIT = 5
MAX_CONSECUTIVE_NARRATION = 2
MAX_NARRATION_RATIO = 0.50
MAX_EXCLAMATION_RATIO = 0.80
MAX_NOTE_RATIO = 0.10
MIN_SHORT15_RATIO = 0.12
MIN_SHORT10_COUNT = 30
MIN_MIA_GAP = 3.0
MIN_MIA_SHORT15_RATIO = 0.20

AI_UNIVERSAL = (
    "某种意义上", "不得不说", "仿佛", "命运", "残酷的真相", "隐约觉得",
    "令人动容", "油然而生", "显而易见", "毫无疑问", "不禁感慨", "难以言喻",
    "耐人寻味", "微妙的平衡", "深邃", "宛如", "犹如",
    "爽点", "高潮设计", "核心钩子", "自行脑补", "温馨提示", "严肃警告",
    "超隔热", "女大佬", "喜剧战神", "纸片人", "优秀游戏", "化学反应",
    "全场沸腾", "鸦雀无声", "直冲天灵盖", "得意扬扬", "热情小蜜蜂", "失联",
)

CHAR_CONNECTORS = (
    "因此", "然而", "此外", "不仅如此", "综上所述", "总而言之",
    "换句话说", "与此同时", "事实上", "实际上", "之所以", "归根结底",
    "诚然", "固然",
)

NARR_FLUFF = (
    "面不改色", "迟迟没落下", "骤然", "戛然而止", "缓缓",
    "不由自主", "默默地", "深深地", "静静地", "微微一笑",
    "眼中闪过", "嘴角微微", "心中暗想", "若有所思",
)

TOUR_GUIDE_RE = re.compile(
    r"不妨去[^，。！？\n]{1,10}看看吧|"
    r"不如先去[^，。！？\n]{1,10}转转|"
    r"先去[^，。！？\n]{1,8}逛逛[^，。！？\n]{0,6}再去|"
    r"接下来[^，。！？\n]{0,6}前往[^，。！？\n]{1,10}吧"
)
PUNCT_SPAM_RE = re.compile(r"！{2,}|？{3,}|！？！？")
NOTE_PATTERN = re.compile(r"纸条|便条|写着|小字|留着一行|字条|纸片")
DIFF_TEXT_RE = re.compile(r'^\+\s*"text"\s*:\s*"((?:\\.|[^"\\])*)"')

CORE_STORY_PROPS = (
    "raine_window", "raine_compass", "raine_map_poster", "raine_bookshelf",
    "home_kettle", "home_map_tube", "home_door_chime",
    "pickle_jar_01", "npc_uncle_ba", "npc_roland", "npc_postman_joe", "road_signpost_01",
    "copper_bellows", "copper_anvil", "canyon_boxes", "canyon_pot", "canyon_valve", "canyon_rolls", "npc_mia",
)


def _walk_lines(node: object, path: str, out: list[tuple[str, dict]]) -> None:
    if isinstance(node, dict):
        if isinstance(node.get("text"), str):
            out.append((path, node))
        for key, value in node.items():
            _walk_lines(value, f"{path}.{key}", out)
    elif isinstance(node, list):
        for idx, item in enumerate(node):
            _walk_lines(item, f"{path}[{idx}]", out)


def _mutually_exclusive(prev: dict, curr: dict) -> bool:
    c1 = prev.get("condition")
    c2 = curr.get("condition")
    if not isinstance(c1, dict) or not isinstance(c2, dict):
        return False
    if set(c1) <= {"flag", "equals"} and set(c2) <= {"flag", "equals"} and "flag" in c1 and c1["flag"] == c2.get("flag"):
        return bool(c1.get("equals", True)) != bool(c2.get("equals", True))
    return False


def _effective_lines(lines: list[dict]) -> list[dict]:
    selected: list[dict] = []
    seen_flags: dict[str, set[bool]] = defaultdict(set)
    for line in lines:
        cond = line.get("condition")
        if isinstance(cond, dict) and set(cond) <= {"flag", "equals"} and "flag" in cond:
            flag = str(cond["flag"])
            val = bool(cond.get("equals", True))
            if (not val) in seen_flags[flag]:
                continue
            seen_flags[flag].add(val)
        selected.append(line)
    return selected


def _check_box_strict(lines: list[dict], label: str, errors: list[str], allow_trailing_dash: bool = True) -> None:
    for idx, line in enumerate(lines):
        text = line.get("text", "")
        if not isinstance(text, str):
            continue
        where = f"[Narrative] {label}[{idx}]"
        if len(text) > MAX_MAIN_CHARS:
            errors.append(f"{where}: exceeds {MAX_MAIN_CHARS} chars ({len(text)}) for pixel UI: {text}")
        if text.count("\n") > MAX_MAIN_NEWLINES:
            errors.append(f"{where}: exceeds {MAX_MAIN_NEWLINES + 1} lines: {text}")
        if "——" in text:
            if not allow_trailing_dash or not text.endswith("——") or text.count("——") > 1:
                errors.append(f"{where}: mid-sentence or dense em-dash (——) forbidden: {text}")


def _check_scene_rhythm(did: str, lines: list[dict], errors: list[str]) -> None:
    effective = _effective_lines(lines)
    narr_run = 0
    prev_line: dict | None = None
    for idx, line in enumerate(lines):
        is_narr = line.get("speaker", "旁白") == "旁白"
        if is_narr:
            if prev_line is not None and prev_line.get("speaker", "旁白") == "旁白" and _mutually_exclusive(prev_line, line):
                narr_run = 1
            else:
                narr_run += 1
            if narr_run > MAX_CONSECUTIVE_NARRATION:
                errors.append(f"[Narrative] dialogues.{did}.lines[{idx}]: {narr_run} consecutive narration boxes (max {MAX_CONSECUTIVE_NARRATION})")
        else:
            narr_run = 0
        prev_line = line

    if len(effective) >= 4:
        narr_count = sum(l.get("speaker", "旁白") == "旁白" for l in effective)
        if narr_count / len(effective) > MAX_NARRATION_RATIO:
            errors.append(
                f"[Narrative] dialogues.{did}: narration ratio {narr_count}/{len(effective)} exceeds {int(MAX_NARRATION_RATIO * 100)}%"
            )

    if len(effective) >= 6:
        exclaim_count = sum("！" in l.get("text", "") for l in effective)
        if exclaim_count / len(effective) > MAX_EXCLAMATION_RATIO:
            errors.append(
                f"[Narrative] dialogues.{did}: exclamation ratio {exclaim_count}/{len(effective)} exceeds {int(MAX_EXCLAMATION_RATIO * 100)}%"
            )
        long_run = 0
        for idx, line in enumerate(effective):
            is_char = line.get("speaker", "旁白") != "旁白"
            if is_char and len(line.get("text", "")) >= MONOTONE_LONG_CHARS:
                long_run += 1
                if long_run >= MONOTONE_RUN_LIMIT:
                    errors.append(
                        f"[Narrative] dialogues.{did}: {long_run} consecutive long character lines (>={MONOTONE_LONG_CHARS} chars); vary cadence"
                    )
                    break
            else:
                long_run = 0


def _check_lexicon_and_punctuation(all_lines: list[tuple[str, dict]], errors: list[str]) -> None:
    for where, line in all_lines:
        text = line.get("text", "")
        speaker = line.get("speaker", "旁白")
        is_narr = speaker == "旁白"
        for term in AI_UNIVERSAL:
            if term in text:
                errors.append(f"[Narrative] {where}: banned AI cliché '{term}': {text}")
        if not is_narr:
            for term in CHAR_CONNECTORS:
                if term in text:
                    errors.append(f"[Narrative] {where}: stiff written connector '{term}' in spoken line: {text}")
            if TOUR_GUIDE_RE.search(text):
                errors.append(f"[Narrative] {where}: mechanical tour-guide transition phrase: {text}")
        else:
            for term in NARR_FLUFF:
                if term in text:
                    errors.append(f"[Narrative] {where}: AI fluff narration phrase '{term}': {text}")
        if PUNCT_SPAM_RE.search(text):
            errors.append(f"[Narrative] {where}: excessive punctuation repetition: {text}")
        if text.count("——") >= 2 and "嗡——" not in text:
            errors.append(f"[Narrative] {where}: dense em-dashes (——) in single box: {text}")


def _check_voice_cadence(data: dict, errors: list[str]) -> None:
    by_speaker: dict[str, list[str]] = defaultdict(list)
    speakers_by_portrait: dict[str, set[str]] = defaultdict(set)
    char_lines: list[str] = []
    narr_lines: list[str] = []

    for section in ("dialogues", "interactables", "skits", "journey"):
        collected: list[tuple[str, dict]] = []
        _walk_lines(data[section][section], section, collected)
        for _, line in collected:
            text = line["text"].strip()
            speaker = line.get("speaker")
            portrait = line.get("portrait")
            if isinstance(portrait, str) and portrait and portrait != "narrator" and isinstance(speaker, str) and speaker:
                speakers_by_portrait[portrait].add(speaker)
            if not isinstance(speaker, str):
                continue
            by_speaker[speaker].append(text)
            if speaker == "旁白":
                narr_lines.append(text)
            else:
                char_lines.append(text)

    for portrait, names in sorted(speakers_by_portrait.items()):
        if len(names) > 1:
            errors.append(f"[Narrative] portrait '{portrait}' has inconsistent speaker names: {sorted(names)}")

    if char_lines:
        short10 = sum(len(t) <= 10 for t in char_lines)
        short15_ratio = sum(len(t) <= 15 for t in char_lines) / len(char_lines)
        if short15_ratio < MIN_SHORT15_RATIO:
            errors.append(f"[Narrative] character short-line ratio (<=15 chars) dropped to {short15_ratio:.3f} (min {MIN_SHORT15_RATIO})")
        if short10 < MIN_SHORT10_COUNT:
            errors.append(f"[Narrative] character ultra-short lines (<=10 chars) dropped to {short10} (min {MIN_SHORT10_COUNT})")

    if narr_lines:
        note_ratio = sum(bool(NOTE_PATTERN.search(t)) for t in narr_lines) / len(narr_lines)
        if note_ratio > MAX_NOTE_RATIO:
            errors.append(f"[Narrative] narration note/slip trope ratio reached {note_ratio:.3f} (max {MAX_NOTE_RATIO})")

    mia = by_speaker.get("米娅", [])
    raine = by_speaker.get("莱恩", [])
    if mia and raine:
        mia_avg = sum(len(t) for t in mia) / len(mia)
        raine_avg = sum(len(t) for t in raine) / len(raine)
        mia_short15 = sum(len(t) <= 15 for t in mia) / len(mia)
        if mia_avg >= raine_avg - MIN_MIA_GAP:
            errors.append(f"[Narrative] voice homogenization: Mia avg ({mia_avg:.1f}) should stay at least {MIN_MIA_GAP:.1f} chars shorter than Raine ({raine_avg:.1f})")
        if mia_short15 < MIN_MIA_SHORT15_RATIO:
            errors.append(f"[Narrative] voice homogenization: Mia <=15-char ratio ({mia_short15:.3f}) dropped below {MIN_MIA_SHORT15_RATIO}")

    skit_lengths = [len(skit["lines"]) for skit in data["skits"]["skits"].values()]
    if skit_lengths and (len(set(skit_lengths)) < 4 or max(skit_lengths) - min(skit_lengths) < 4):
        errors.append(f"[Narrative] camp skit lengths became too uniform: {sorted(skit_lengths)}")


def _check_lore_and_docs(data: dict, root: Path, errors: list[str]) -> None:
    for table_name in ("books", "codex", "items"):
        if table_name not in data:
            continue
        raw = str(data[table_name])
        for term in AI_UNIVERSAL:
            if term in raw:
                errors.append(f"[Narrative] data/{table_name}.json: banned AI cliché '{term}'")

    story_bible = root / "docs/story_bible.md"
    if story_bible.is_file():
        content = story_bible.read_text(encoding="utf-8")
        for term in AI_UNIVERSAL:
            if term in content:
                errors.append(f"[Narrative] docs/story_bible.md: banned AI cliché '{term}'")
        if content.count("——") > 8:
            errors.append(f"[Narrative] docs/story_bible.md: too many em-dashes ({content.count('——')} > 8)")

    regions_dir = root / "docs/regions"
    if regions_dir.is_dir():
        for doc in sorted(regions_dir.glob("0[0-6]_*.md")):
            content = doc.read_text(encoding="utf-8")
            rel = doc.relative_to(root).as_posix()
            for term in AI_UNIVERSAL:
                if term in content:
                    errors.append(f"[Narrative] {rel}: banned AI cliché '{term}'")
            if content.count("——") > 3:
                errors.append(f"[Narrative] {rel}: too many em-dashes ({content.count('——')} > 3)")


def check(data: dict, root: Path) -> list[str]:
    errors: list[str] = []
    if not isinstance(data, dict) or not {"dialogues", "interactables", "skits", "journey"} <= data.keys():
        return errors

    for did, dlg in data["dialogues"].get("dialogues", {}).items():
        lines = dlg.get("lines", [])
        _check_box_strict(lines, f"dialogues.{did}.lines", errors)
        _check_scene_rhythm(did, lines, errors)

    morning = data["journey"].get("journey", {}).get("morning", {})
    for step_id, step in morning.get("steps", {}).items():
        _check_box_strict(step.get("lines", []), f"journey.morning.steps.{step_id}.lines", errors)
        for idx, branch in enumerate(step.get("choices", [])):
            _check_box_strict(branch.get("lines", []), f"journey.morning.steps.{step_id}.choices[{idx}].lines", errors)
    for key in ("early", "jar"):
        _check_box_strict(morning.get(key, []), f"journey.morning.{key}", errors)

    for sid, skit in data["skits"].get("skits", {}).items():
        _check_box_strict(skit.get("lines", []), f"skits.{sid}.lines", errors)

    props = data["interactables"].get("interactables", {})
    for pid in CORE_STORY_PROPS:
        if pid not in props:
            continue
        for idx, block in enumerate(props[pid].get("default", [])):
            _check_box_strict(block.get("lines", []), f"interactables.{pid}.default[{idx}].lines", errors)

    all_lines: list[tuple[str, dict]] = []
    for section in ("dialogues", "interactables", "skits", "journey", "path_actions"):
        if section in data and isinstance(data[section], dict) and section in data[section]:
            _walk_lines(data[section][section], section, all_lines)
    _check_lexicon_and_punctuation(all_lines, errors)
    _check_voice_cadence(data, errors)
    _check_lore_and_docs(data, root, errors)
    return errors


def review_diff_text(diff_text: str) -> list[str]:
    hints: list[str] = []
    current_file = ""
    for raw in diff_text.splitlines():
        if raw.startswith("+++ b/"):
            current_file = raw[6:]
            continue
        if not current_file.startswith("data/regions/") or not current_file.endswith("/interactables.json"):
            continue
        match = DIFF_TEXT_RE.match(raw)
        if not match:
            continue
        text = match.group(1).replace('\\"', '"').replace("\\n", "\n")
        if len(text) > MAX_MAIN_CHARS:
            hints.append(f"{current_file}: added interactable text exceeds {MAX_MAIN_CHARS} chars ({len(text)}): {text}")
        if "——" in text and not text.endswith("——"):
            hints.append(f"{current_file}: added interactable text uses mid-sentence em-dash: {text}")
    return hints


def review_changes(root: Path) -> None:
    if not (root / ".git").exists():
        return
    diff = subprocess.check_output(
        ["git", "diff", "-U0", "HEAD", "--", "data/regions"],
        cwd=root,
        text=True,
        errors="replace",
    )
    for hint in review_diff_text(diff):
        print("[Review][Narrative]", hint)
