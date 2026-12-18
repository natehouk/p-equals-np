# Rebuilding the pequalsnp.org publication

The reference release is `origin/master` at `1d557b472447a178f1420ba7b80689599bced393`.
Its `public/` Git tree is `737334f9eb0e1ad9ced5e3fbb7d3887154574ab1`.
Reproduce the static publication and its repository links. Treat all supplied
article text, Markdown and Lean content as fixed editorial inputs. Research,
proof development and evaluation are outside this specification.

## What ships

The baseline tree contains no agent instructions, prior spec, decision records,
test suite, CI workflow or package manifest. The decisions are recorded in
`README.md`, `netlify.toml`, and the CSS comments. History introduced the
site in `ed85bac`, the Markdown document in `0ea6f75`, the Lean file and
toolchain in `30b9963`, and its site link in `1d557b4`. No pending redesign
or build pipeline is specified. The verification and recovery steps below
are operator guidance.

Keep the repository layout intact. The six baseline root files stay
outside the web root. GitHub visibility is separate.

| Path | Role |
| --- | --- |
| `README.md` | Repository landing page with relative links to both documents, the site URL, preview, deployment and editing instructions |
| `PROOF.md`, `PEqualsNP.lean` | Independent source documents, retained verbatim. Neither generates HTML. |
| `lean-toolchain` | Pin for the separate optional source check |
| `LICENSE` | Preserve the MIT notice and terms |
| `netlify.toml` | Hosting configuration, read from the project root |

Serve only the 14 files under `public/`. Keep this specification outside that
directory too. The files are the entire application state. All visitors have
the same anonymous read access. There are no sessions, write endpoints,
forms, cookies set by application code, browser storage, database, background
jobs or runtime services. Navigation changes the URL and scroll position.
Browser preferences select the appearance. No secrets or environment variable
names appear in the build contract.

## HTTP and navigation

Mount at the origin root. Paths and filename case matter. Use ordinary static
GET and HEAD handling, with HEAD returning headers without the body. For
example, `GET / HTTP/1.1` with host `pequalsnp.org` returns 200 and the
UTF-8 English HTML in `public/index.html`. Use the corresponding media types
for HTML, CSS, SVG, PNG, plain text, XML and WOFF2. Preserve these files and
root-relative resource links without bundling or URL rewriting.

| Request | Expected content |
| --- | --- |
| `/` | Index document, also stored as `/index.html`. Host normalization of explicit HTML paths is external. |
| `/styles.css` | Shared stylesheet for both documents |
| `/favicon.svg` | 32-unit square viewBox, two red bars |
| `/og.png` | Supplied 1200 × 630 RGB masthead capture |
| `/robots.txt` | User-agent `*`, allow `/`, sitemap `https://pequalsnp.org/sitemap.xml` |
| `/sitemap.xml` | Sitemap 0.9 XML with one URL, `https://pequalsnp.org/`, lastmod `2026-11-26` |
| `/fonts/<filename>` | Five font files and two license notices listed below |
| Missing path such as `/missing-page` or `/PROOF.md` | Expect hosted 404 with `public/404.html` body. No application fallback to the home page. |

Both HTML files declare UTF-8, device-width viewport at initial scale 1,
light and dark color schemes, favicon and stylesheet. The error document
uses title `Page not found | P = NP`, robots `noindex`, heading `404`,
message “There is no page at this address.” and “Read the thesis” linking to
`/`. Keep its resource URLs absolute from the root even on nested errors.

### Home document

Copy the supplied head fields and prose exactly from the release fixture.
The canonical URL, Open Graph URL and citation public URL all equal
`https://pequalsnp.org/`. Preserve title and matching citation title,
description, author Nathaniel J. Houk, citation author in surname-first order,
citation date `2026/11/26` and visible byline time `datetime="2026-11-26"`.
Keep the article Open Graph type, site name, title, distinct description,
absolute image URL `https://pequalsnp.org/og.png`, width, height, alt text
and Twitter `summary_large_image` card. Match theme colors to the paper
colors below. Preload normal serif 400 and normal sans 700 with
`as="font"`, `type="font/woff2"` and `crossorigin`.

Preserve the reading order in `public/index.html` even with styling disabled.

1. A single `.page` wraps a masthead with one h1, italic standfirst and byline.
2. The main landmark contains an opening section labeled by `thesis`, then
   four numbered sections with IDs `classical`, `quantum`, `qdag`, `oracle`
   in that order. Each uses `aria-labelledby` pointing to its h2 ID formed
   by prefixing `h-` to the section ID. A separate result paragraph follows.
3. The footer has three sections labeled by `h-refs`, `h-lean`, `h-cite`,
   then a repository credit. The ordered reference list uses bracketed
   numbering. Following `/#ref-1` targets its first item in the same page.
   The fragment stays in the browser. Preserve these four outbound hrefs
   in document order, with ordinary anchor navigation.

   - `https://doi.org/10.1145/800157.805047`
   - `https://github.com/natehouk/p-equals-np/blob/master/PEqualsNP.lean`
   - `https://pequalsnp.org/`
   - `https://github.com/natehouk/p-equals-np`

External destination failures affect only users following those links.
There is no client-side retry or embedded third-party content.

### Presentation and assets

Use the supplied `public/styles.css` and inline decorative SVG geometry in
`public/index.html` as the rendering reference. No JavaScript or inline
styles are required. Self-host `libertinus-{family}-latin-{weight}-{style}.woff2`
under `public/fonts/`. The exact combinations are serif 400 normal, serif
400 italic, serif 600 normal, sans 400 normal and sans 700 normal. Include
`OFL-LibertinusSerif.txt` and `OFL-LibertinusSans.txt` (SIL OFL 1.1).
Use swap display with local fallbacks ending in serif and sans-serif so
font failures leave readable text.

- Center a border-box column up to 43rem wide with horizontal padding
  `clamp(1.25rem, 5vw, 2.5rem)`. Use serif body text at 1.25rem/1.5,
  lead 1.5rem and bold sans headings 1.4375rem. Keep `.cc` upright sans,
  `.eq` unbroken, link underlines and visible keyboard focus.
- Light paper, ink, secondary text, rule and accent are respectively
  `#ffffff`, `#14213d`, `#5a667b`, `#d5dce6`, `#b8202a`.
  Dark preference changes them to `#0f1626`, `#e8ecf4`, `#9aa6bc`,
  `#27324a`, `#ff7a6b`.
- Anchor the margin line under the first title stem. Title size is
  `clamp(5rem, 24.5vw, 14rem)`, with `--rail-x` at 0.124 times that
  size. Reserve this offset plus half the branch spacing plus 1.25rem.
  Keep the hollow opening node, single line, SVG fork after section two,
  parallel lines at section three, SVG merge before section four and
  accent line ending at a double circle. Hide decorative nodes and joins
  from accessibility APIs and keep SVGs unfocusable.
- At widths up to 34rem reduce body to 1.125rem and lead and headings to
  1.3125rem. Half-spacing, node radius and join height change from
  0.5/0.3125/2.5rem to 0.375/0.25/2rem. In print remove column limits,
  padding and link decoration, use monochrome on white, size title/body/
  lead/headings at 72/11/13/12pt and discourage breaks inside steps and
  footer sections.

## Hosting contract

Reproduce `netlify.toml` with `[build].publish` set to `public`, no build
command and two `[[headers]]` entries using `for` and `[headers.values]`.
The schema reference is editor metadata. For `/*` return these headers.

```http
Content-Security-Policy: default-src 'none'; style-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: strict-origin-when-cross-origin
Permissions-Policy: camera=(), geolocation=(), microphone=()
```

Additionally apply `Cache-Control: public, max-age=31536000, immutable`
to `/fonts/*`, including notices. Preserve existing bytes at immutable URLs.
Use new names and change preload and CSS links together for future font
replacements. The policy blocks inline style, scripts, framing and form
submission. Check resource paths, MIME types and policy violations when
styles or images fail.

## Rebuild, migration and operations

1. Obtain the baseline Git objects or a trusted export including the binary
   assets. An exact rebuild depends on these inputs. No font generation or
   screenshot capture tooling is tracked. In a separate empty destination
   the following extracts the full release from an existing clone.

   ```sh
   base=1d557b472447a178f1420ba7b80689599bced393
   mkdir publication-copy && git archive "$base" | tar -x -C publication-copy
   ```

2. Work from the extracted root or a clean checkout. No install, compilation
   or Markdown conversion is needed. With Python 3, run
   `python3 -m http.server 8000 --bind 127.0.0.1 --directory public`.
   Visit `http://127.0.0.1:8000/` and `/404.html`. Stop with Ctrl+C.
   A busy port requires a free port and matching preview URL. The preview
   server supplies generic missing-file errors and omits the Netlify headers.
3. Separately, `README.md` documents `lean PEqualsNP.lean` from the root
   with `leanprover/lean4:v4.36.0` already available and no additional
   packages. Success means exit zero for that file. Missing tooling or
   diagnostics should be reported separately. Publishing never invokes it.
4. For a host migration retain the same origin, paths, error handling,
   headers and file bytes. There is no user data to transfer. Per
   `README.md`, pushes to `master` trigger Netlify publishing. Repository
   write access, connected project, deployment permissions, production
   branch selection, DNS and HTTPS provisioning are external requirements.
   Verify these with the operator before cutover. No live state is asserted.
5. Keep the prior release available until checks pass. On regression restore
   the previous deployment or revert the publication change through normal
   Git history. Check the published directory and host configuration before
   retrying. Future masthead edits require checking rail alignment and
   recapturing `og.png` per `README.md`. Document copies and metadata are
   edited independently.

## Parity checklist

- [ ] From the checkout intended for publication, extract the release as
  in step 1 and run this check with Python 3 and assertions enabled.
  Expect exit zero and no output. It compares both the extracted copy
  and the current checkout to the baseline, including binary assets.
  It permits extra repository documentation outside the web root.

```sh
python3 - <<'PY'
from pathlib import Path
from subprocess import check_output
base = "1d557b472447a178f1420ba7b80689599bced393"
files = check_output(["git", "ls-tree", "-r", "--name-only", base], text=True).splitlines()
published = {name for name in files if name.startswith("public/")}
assert len(published) == 14
for root in (Path("publication-copy"), Path(".")):
    web = root / "public"
    assert not web.is_symlink(), web
    entries = list(web.rglob("*"))
    for entry in entries:
        assert not entry.is_symlink(), entry
    assert published == {p.relative_to(root).as_posix() for p in entries if p.is_file()}
    for name in files:
        assert (root / name).read_bytes() == check_output(["git", "show", base + ":" + name]), name
```

- [ ] At 390px and 1280px with default browser text size, inspect both
  schemes, title alignment, continuous joins, reading order, visible focus
  and print preview. Disable fonts to check fallbacks.
- [ ] Follow the internal reference and error-page return link. Match all
  four external hrefs without requiring network access. Confirm the head,
  crawler files, dates, image size and local font links against the fixtures.
- [ ] On an authorized staging host verify successful requests for every
  asset, a nested unknown path returning the custom 404, the five global
  headers and the extra font cache header. Confirm repository-only files
  cannot be downloaded from the site. These checks require hosting access.
