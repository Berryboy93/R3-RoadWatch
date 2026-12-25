#!/usr/bin/env bash
set -Eeuo pipefail

# R3 RoadWatch v2.1 visual-only polish installer.
# Creates a NEW HTML file; never edits or overwrites the established prototype.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="${1:-$HOME/Downloads/R3-RoadWatch/R3-RoadWatch-UI-Prototype-v2.1.html}"
CSS="$SCRIPT_DIR/R3-RoadWatch-UI-Polish-v1.css"
OUT="$(dirname -- "$SOURCE")/R3-RoadWatch-UI-Prototype-v2.1-POLISHED.html"

printf '%s\n' '==============================================' ' R3 ROADWATCH — VISUAL-ONLY POLISH' ' SOURCE PRESERVED / NEW OUTPUT ONLY' '=============================================='

[[ -f "$SOURCE" && -r "$SOURCE" ]] || { echo "ABORT: Source HTML missing or unreadable: $SOURCE" >&2; exit 1; }
[[ ! -L "$SOURCE" ]] || { echo "ABORT: Source is a symlink; inspect it before proceeding." >&2; exit 1; }
[[ -f "$CSS" && -r "$CSS" ]] || { echo "ABORT: CSS package file missing: $CSS" >&2; exit 1; }
[[ "$SOURCE" != "$OUT" ]] || { echo "ABORT: Output path resolves to source path." >&2; exit 1; }
[[ ! -e "$OUT" ]] || { echo "ABORT: Output already exists; refusing to overwrite: $OUT" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo 'ABORT: python3 is required.' >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo 'ABORT: node is required for JavaScript syntax verification.' >&2; exit 1; }

SOURCE_SHA_BEFORE="$(sha256sum -- "$SOURCE" | awk '{print $1}')"

python3 - "$SOURCE" "$CSS" "$OUT" <<'PY'
from __future__ import annotations
import hashlib
import os
import re
import subprocess
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path

source_path, css_path, output_path = map(Path, sys.argv[1:4])
source = source_path.read_text(encoding="utf-8")
css = css_path.read_text(encoding="utf-8")

# Fail closed if the input is not the expected single-document prototype.
if source.lower().count("<style") != 1 or source.lower().count("</style>") != 1:
    raise SystemExit("ABORT: Expected exactly one style element; no output created.")
if source.lower().count("<script") != 1 or source.lower().count("</script>") != 1:
    raise SystemExit("ABORT: Expected exactly one script element; no output created.")
if "R3 ROADWATCH — v2.1 visual refinement" in source:
    raise SystemExit("ABORT: The visual polish appears to be already embedded in the source.")

style_close = re.search(r"</style\s*>", source, flags=re.IGNORECASE)
if not style_close:
    raise SystemExit("ABORT: Style closing tag not found.")
script_match = re.search(r"<script\b[^>]*>(.*?)</script\s*>", source, flags=re.IGNORECASE | re.DOTALL)
if not script_match:
    raise SystemExit("ABORT: Script block not found.")
original_js = script_match.group(1)

addition = "\n\n/* ===== R3 ROADWATCH — PRESENTATION-ONLY POLISH ===== */\n" + css + "\n/* ===== END R3 ROADWATCH VISUAL POLISH ===== */\n"
output = source[:style_close.start()] + addition + source[style_close.start():]

# Prove the original inline JavaScript is byte-for-byte unchanged.
new_script_match = re.search(r"<script\b[^>]*>(.*?)</script\s*>", output, flags=re.IGNORECASE | re.DOTALL)
if not new_script_match or new_script_match.group(1) != original_js:
    raise SystemExit("ABORT: Inline JavaScript integrity comparison failed.")

class StructureCheck(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.ids = []
        self.errors = []
    def handle_starttag(self, tag, attrs):
        values = dict(attrs)
        if "id" in values:
            self.ids.append(values["id"])
    def error(self, message):
        self.errors.append(message)

parser = StructureCheck()
parser.feed(output)
parser.close()
if parser.errors:
    raise SystemExit("ABORT: HTML parser reported errors: " + "; ".join(parser.errors))
duplicates = sorted({value for value in parser.ids if parser.ids.count(value) > 1})
if duplicates:
    raise SystemExit("ABORT: Duplicate IDs detected: " + ", ".join(duplicates))

# Check JavaScript syntax without changing the source or output.
with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".js", delete=False) as tmp:
    tmp.write(original_js)
    js_path = Path(tmp.name)
try:
    result = subprocess.run(["node", "--check", str(js_path)], capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit("ABORT: Existing JavaScript syntax check failed:\n" + result.stderr)
finally:
    js_path.unlink(missing_ok=True)

# Create output atomically and without clobbering an existing file.
output_path.parent.mkdir(parents=False, exist_ok=True)
with tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="", dir=output_path.parent, prefix=".roadwatch-polish-", suffix=".tmp", delete=False) as tmp:
    tmp.write(output)
    tmp.flush()
    os.fsync(tmp.fileno())
    temp_path = Path(tmp.name)
os.chmod(temp_path, 0o644)
try:
    os.link(temp_path, output_path)
except FileExistsError:
    temp_path.unlink(missing_ok=True)
    raise SystemExit("ABORT: Output appeared during generation; existing file preserved.")
finally:
    temp_path.unlink(missing_ok=True)

print("HTML_PARSE=PASS")
print(f"UNIQUE_IDS={len(parser.ids)}")
print("DUPLICATE_IDS=0")
print("INLINE_JS_IDENTICAL=PASS")
print("NODE_SYNTAX=PASS")
print(f"OUTPUT_BYTES={output_path.stat().st_size}")
print("OUTPUT_SHA256=" + hashlib.sha256(output_path.read_bytes()).hexdigest())
print("OUTPUT=" + str(output_path))
PY

SOURCE_SHA_AFTER="$(sha256sum -- "$SOURCE" | awk '{print $1}')"
[[ "$SOURCE_SHA_BEFORE" == "$SOURCE_SHA_AFTER" ]] || { echo 'CRITICAL: Source file hash changed during operation.' >&2; exit 1; }

printf '\nSOURCE_SHA256=%s\n' "$SOURCE_SHA_AFTER"
printf '%s\n' 'SOURCE_UNCHANGED=PASS' 'INSTALLATION_COMPLETE'
