"""Check local documentation links and the installer’s release metadata contract."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
docs = [*root.glob("*.md"), *(root / "docs").glob("*.md")]
for doc in docs:
    text = doc.read_text(encoding="utf-8")
    links = re.findall(r'\]\(([^)]+)\)|(?:href|src)="([^"]+)"', text)
    for markdown, html in links:
        link = markdown or html
        if link.startswith("https://"):
            continue
        name, _, anchor = link.partition("#")
        target = (doc.parent / name).resolve() if name else doc
        if root not in target.parents or not target.is_file():
            raise ValueError(f"{doc.name}: broken link {link}")
        if anchor:
            headings = re.findall(r"^#+ (.+)$", target.read_text(encoding="utf-8"), re.M)
            ids = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-") for h in headings}
            if anchor not in ids:
                raise ValueError(f"{doc.name}: missing heading {link}")

ET.parse(root / "docs/mxswipe.svg")
cask = (root / "Casks/mxswipe.rb").read_text()
for field, pattern in [("version", r"\d+\.\d+\.\d+"), ("sha256", r"[a-f0-9]{64}")]:
    values = re.findall(rf'^  {field} "([^"]+)"$', cask, re.M)
    if len(values) != 1 or not re.fullmatch(pattern, values[0]):
        raise ValueError(f"Installer cannot read cask field {field}")
print(f"Checked {len(docs)} Markdown files, banner and cask metadata.")
