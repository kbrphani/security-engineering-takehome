"""Check the local Markdown links and every numbered evidence case."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
pages = {
    path: path.read_text(encoding="utf-8")
    for path in root.rglob("*.md")
    if not {".terraform", ".git"}.intersection(path.parts)
}
images = set()
cases = set()
references = 0

for path, text in pages.items():
    for link in re.findall(r"\]\(([^)]+)\)", text):
        if link.startswith("https://"):
            continue
        filename, _, anchor = link.partition("#")
        target = (path.parent / filename).resolve() if filename else path
        if root not in target.parents or not target.exists():
            raise ValueError(f"{path.name}: broken local link {link}")
        if anchor:
            headings = re.findall(r"^#+ +(.+)$", pages[target], re.MULTILINE)
            slugs = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-") for h in headings}
            if anchor not in slugs:
                raise ValueError(f"{path.name}: missing section {link}")
        if target.suffix == ".png":
            if not target.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
                raise ValueError(f"Invalid PNG: {target}")
            images.add(target)
        references += 1

    if path.parent.name != "evidence":
        continue
    sections = re.split(r"^## ([A-Z]\d\d)$", text, flags=re.MULTILINE)
    reports = [body for file, body in pages.items() if file.parent == path.parent.parent]
    for case, body in zip(sections[1::2], sections[2::2]):
        if case in cases or not any(f"[{case}](evidence/README.md#{case.lower()})" in report
                                    for report in reports):
            raise ValueError(f"Duplicate or unlinked case: {case}")
        if re.findall(r"^(\d+)\. ", body, re.MULTILINE) != ["1", "2", "3"]:
            raise ValueError(f"Missing or unordered steps for {case}")
        cases.add(case)

expected = {f"{prefix}{number:02d}" for prefix, count in
            {"E": 12, "N": 7, "I": 3, "S": 9, "D": 10, "Q": 21}.items()
            for number in range(1, count + 1)}
if cases != expected or len(images) != 8 or images != set(root.glob("part*/evidence/*.png")):
    raise ValueError(f"Check the case list and image links. Case differences: {cases ^ expected}")
print(f"Evidence OK: {len(cases)} cases, {len(images)} screenshots, {references} local links")
