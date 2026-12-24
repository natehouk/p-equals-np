"""Fail when a tracked file misspells the site domain or uses a wrong canonical.

The only canonical domain is pequalsnp.org. The repository name
natehouk/p-equals-np and the Netlify host p-equals-np.netlify.app are correct.
Run from anywhere: python3 -B interfaces/check_domain.py
"""

import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
DOMAIN = "pequalsnp.org"
# Spelled in pieces so that this file passes its own check.
WRONG = re.compile(
    "|".join(
        [
            "p-" + r"equalsnp\.org",
            "pequals-" + r"np\.org",
            "p-equals-" + r"np\.org",
            "p-equal-" + r"np\.org",
            "pequalnp" + r"\.org",
            "pequalsnp" + r"\.(com|net|io|dev|co)\b",
            r"www\." + r"pequalsnp\.org",
            "http://" + r"pequalsnp\.org",
        ]
    ),
    re.I,
)
# Tags that name the page's own address must use the canonical domain.
CANONICAL = re.compile(
    r'(?:<loc>|"(?:url|@id|mainEntityOfPage|image)":")https?://([^/"<]+)'
)
# Canonical links and Open Graph addresses, with attributes in any order or quoting.
TAG = re.compile(r"<(?:link|meta)\b[^>]*>", re.I)
OWN = re.compile(
    r"""\b(?:rel\s*=\s*["']?canonical|property\s*=\s*["']?og:(?:url|image))\b""", re.I
)
ADDRESS = re.compile(
    r"""\b(?:href|content)\s*=\s*["']?\s*(?:https?:)?//([^/"'\s>]+)""", re.I
)
BINARY = {".pdf", ".png", ".ico", ".woff2"}


def problems():
    names = subprocess.check_output(["git", "ls-files", "-z"], cwd=REPO).split(b"\0")
    for name in filter(None, names):
        path = REPO / name.decode()
        if path.suffix in BINARY or not path.is_file():
            continue
        text = path.read_text(errors="replace")
        for match in WRONG.finditer(text):
            yield f"{name.decode()}: wrong domain {match.group(0)!r}"
        if REPO / "public" in path.parents:
            hosts = CANONICAL.findall(text)
            for tag in filter(OWN.search, TAG.findall(text)):
                hosts += ADDRESS.findall(tag)
            for host in hosts:
                if host not in (DOMAIN, "schema.org"):
                    yield f"{name.decode()}: canonical host {host!r} is not {DOMAIN}"


if __name__ == "__main__":
    found = list(problems())
    print("\n".join(found) or f"ok: {DOMAIN} is the only site domain in tracked files")
    sys.exit(1 if found else 0)
