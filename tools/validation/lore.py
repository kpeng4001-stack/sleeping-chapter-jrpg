"""Validate numbered book notes and clues visible before their story beats."""

import re

NOTE_MARK = re.compile(r"[⁰¹²³⁴⁵⁶⁷⁸⁹]+")

EARLY_CLUES = {
    "codex_raine_father": ("炖菜", "铁砧酒馆", "断桅"),
    "codex_maud": ("假天书",),
    "codex_uncle_ba": ("借据", "旧平底锅"),
    "codex_noah": ("柴耗", "木柴", "复核人", "冬粮契约"),
    "book_shield_cooking": ("酒馆账台", "炖菜改良方"),
    "book_red_forge_history": ("守阀记录", "白瓷片"),
}


def check(data: dict) -> list[str]:
    errors = []
    for section, entries in (("books", data["books"]["books"]), ("codex", data["codex"]["entries"])):
        for key, entry in entries.items():
            where = f"[Lore] {section}.{key}"
            for clue in EARLY_CLUES.get(key, ()):
                if clue in str(entry):
                    errors.append(f"{where}: reveals a later or optional clue '{clue}'")
            if section != "books":
                continue
            for index, page in enumerate(entry["pages"]):
                path = f"{where}.pages[{index}]"
                if not isinstance(page["body"], str):
                    errors.append(f"{path}.body: expected text")
                    continue
                references = NOTE_MARK.findall(page["body"])
                markers = []
                for pos, note in enumerate(page.get("footnotes", [])):
                    mark = NOTE_MARK.match(note)
                    if mark:
                        markers.append(mark.group())
                        if not note[mark.end():].strip():
                            errors.append(f"{path}.footnotes[{pos}]: empty note")
                if references != markers or len(set(markers)) != len(markers):
                    errors.append(f"{path}: note references {references} do not match unique footnotes {markers}")
    return errors
