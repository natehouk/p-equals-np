"""Keep the home page's inline CSS and its CSP hash in step with public/styles.css.

The home page inlines the stylesheet, with the font files embedded, so that its
first paint needs one request and always has the right typeface. Edit
public/styles.css, then run this file to copy it into public/index.html and to
put the matching hash in netlify.toml.
"""

import base64, hashlib, re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
STYLE = re.compile(r"<style>.*?</style>", re.S)
FONT = re.compile(r'url\("(/fonts/[^"]+)"\)')
SOURCE = re.compile(r"style-src [^;]*;")


def embed(match):
    data = base64.b64encode((REPO / "public" / match[1][1:]).read_bytes()).decode()
    return f'url("data:font/woff2;base64,{data}")'


def synced():
    """The files as they should be, by path."""
    css = (REPO / "public/styles.css").read_text(encoding="utf-8")
    # An embedded font needs no request, so waiting for it is brief. With
    # "optional" the browser can still paint the fallback before decoding it.
    css = css.replace("font-display: optional", "font-display: block")
    css = "\n" + FONT.sub(embed, css)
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
