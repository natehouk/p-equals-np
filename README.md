# p-equals-np
The resolution of the MAD Paradox in 2015 led to the solution of the P vs. NP problem.

The same argument as on the site is in [PROOF.md](PROOF.md).

It is also stated in Lean 4 in [PEqualsNP.lean](PEqualsNP.lean): the four claims are hypotheses, and Lean checks that the closing claim follows from them. Check it with `lean PEqualsNP.lean` (Lean 4.36.0, no dependencies).

## The site

[pequalsnp.org](https://pequalsnp.org) is a single static page: the thesis, four claims, and a margin graph that draws the argument (one path, a fork that holds both answers, and the merge where it collapses).

```
public/
  index.html      the page, with styles.css and the fonts inlined
  styles.css      all styling, light and dark, print
  404.html        not-found page
  fonts/          Libertinus Serif and Sans (SIL OFL 1.1, licences included)
  favicon.svg, og.png, robots.txt, sitemap.xml
netlify.toml      publish directory and response headers
```

There is no build step. After editing `styles.css`, run `python3 interfaces/home_css.py`: it copies the stylesheet, with the font files embedded, into the home page and puts its hash in the content security policy. `interfaces/test_api.py` fails if they differ. The thesis and papers use no JavaScript. The API guide at `/api/v1/` loads one small script for its request form, and one Netlify Function in `netlify/functions/verify` recomputes verification requests.

## Preview locally

```sh
python3 -m http.server 8000 --directory public
```

Then open http://localhost:8000. For the API with its version headers and verification operations, run `node interfaces/serve.mjs 8000` instead.

## Deploy

Netlify serves `public/` on every push to `master`. Headers, including the content security policy, are set in `netlify.toml`. The policy allows only same-origin styles, fonts, images, scripts and requests, plus the one inline stylesheet on the home page, by its SHA-256 hash. It also allows `data:` fonts, which that stylesheet embeds. The home page therefore paints from a single request, always in Libertinus, and its Lighthouse score does not depend on when fonts arrive. Inline `style` attributes, inline scripts and any other inline stylesheet will not run. The JSON-LD block on the home page is data and is not executed. The other pages load the font files with `font-display: optional`, which keeps the layout from shifting: a first visit on a slow connection may show the fallback typeface.

Every deploy, including previews, is gated by `@netlify/plugin-lighthouse`: it audits the home page once and fails the deploy when performance, accessibility, best practices or SEO scores under 100. The plugin runs a single audit and has no median option, so a noisy run can block a good deploy. Retry the deploy in that case. Changing the thresholds in `netlify.toml` needs the owner's approval.

## Editing notes

- The font files hold only the characters the site uses: ASCII, no-break space, `© · × – — ‘ ’ ‚ ‛ “ ” … −`. Other characters show in the fallback typeface. To add one, subset the [Libertinus](https://github.com/googlefonts/libertinus) originals again with `pyftsubset --layout-features='*' --no-hinting --flavor=woff2` use new file names, because fonts are cached as immutable, and run `python3 interfaces/home_css.py`.
- The end matter uses `content-visibility: auto`, so browsers lay it out only when it nears the screen. If its length changes much, update the `--endmatter` estimates in `styles.css`.
- Complexity classes are wrapped in `<span class="cc">` so they are set upright in sans, as `\mathsf` does in print.
- The margin graph is drawn in CSS. Its position is tied to the title: `--rail-x` in `styles.css` places the path under the stem of the P, so change the two together.
- `og.png` is a 1200 × 630 capture of the top of the page. Re-capture it if the masthead changes.

## Graph census interfaces

See the [API and client guide](interfaces/README.md) for the versioned REST
resources under `/api/v1`, request-time verification, the TypeScript, Rust and
Python SDKs, the terminal browser, MCP stdio tools and offline replay. The
[versioning policy](interfaces/VERSIONING.md) and [changelog](interfaces/CHANGELOG.md)
are beside it. The only canonical domain is `pequalsnp.org`.
