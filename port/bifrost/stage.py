"""Prepare verified upstream inputs in the temporary Bifrost checkout."""
import os
from pathlib import Path

v = os.environ["SHEN_KERNEL"]
src = Path(os.environ["BIFROST_KERNEL"])
sha = os.environ["BIFROST_SHA256"]
if (src / "VERSION").read_text().strip() != v:
    raise SystemExit("kernel version mismatch")

def edit(name, old, new):
    path = Path(name)
    text = path.read_text()
    if text.count(old) != 1:
        raise SystemExit(f"review changed anchor in {name}: {old}")
    path.write_text(text.replace(old, new))

import re
commit = os.environ["SHEN_RELEASE_COMMIT"]
if not re.fullmatch("[a-f0-9]{40}", commit):
    raise SystemExit("expected full upstream release commit")

anchor = "  versions = {"
entry = f'    "{v}" = {{ commit = "{commit}"; sha256 = "{sha}"; reference = null; }};'
edit("nix/kernels.nix", anchor, anchor + "\n" + entry)
edit("scripts/differential.sh", 'SUPPORTED="', f'SUPPORTED="{v} ')
