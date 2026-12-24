"""Keep the home page's inline CSS and its CSP hash equal to public/styles.css.

The home page inlines the stylesheet so that nothing blocks its first paint.
Edit public/styles.css, then run this file to copy it into public/index.html
and to put the matching hash in netlify.toml.
"""

import base64, hashlib, re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
STYLE = re.compile(r"<style>.*?</style>", re.S)
SOURCE = re.compile(r"style-src [^;]*;")


def synced():
    """The files as they should be, by path."""
    css = "\n" + (REPO / "public/styles.css").read_text(encoding="utf-8")
    digest = base64.b64encode(hashlib.sha256(css.encode()).digest()).decode()
    result = {}
    for name, pattern, value in (
        ("public/index.html", STYLE, f"<style>{css}</style>"),
        ("netlify.toml", SOURCE, f"style-src 'self' 'sha256-{digest}';"),
    ):
        text, count = pattern.subn(
            lambda _: value, (REPO / name).read_text(encoding="utf-8")
        )
        if count != 1:
            raise SystemExit(f"{name}: expected one place for the CSS, found {count}")
        result[REPO / name] = text
    return result


if __name__ == "__main__":
    for path, text in synced().items():
        path.write_text(text, encoding="utf-8")
