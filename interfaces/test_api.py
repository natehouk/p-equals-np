import asyncio, html, json, os, re, sys, subprocess, tomllib, unittest
from contextlib import contextmanager
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from unittest.mock import patch
from jsonschema import Draft202012Validator
from openapi_spec_validator import validate
from mcp import ClientSession, StdioServerParameters, stdio_client
import check_domain, home_css
from census import Client, ROOT

REPO = ROOT.parent
SPEC = json.loads((ROOT / "api/v1/openapi.json").read_text())
VERSION = SPEC["info"]["version"]


@contextmanager
def preview():
    """Static site plus the verification function, as `node interfaces/serve.mjs`."""
    server = subprocess.Popen(
        ["node", str(REPO / "interfaces/serve.mjs"), "0"], stdout=subprocess.PIPE
    )
    try:
        yield server.stdout.readline().decode().strip()
    finally:
        server.terminate()
        server.wait()
        server.stdout.close()


def fetch(url, method="GET", body=None, headers={}):
    try:
        response = urlopen(Request(url, body, headers, method=method), timeout=60)
    except HTTPError as error:
        response = error
    with response:
        return response.status, response.headers, response.read()


def check(name, value):
    Draft202012Validator(
        {"components": SPEC["components"], "$ref": "#/components/schemas/" + name}
    ).validate(value)


class Tests(unittest.TestCase):
    def test_preview(self):
        with preview() as origin:
            self.check_site(Client(origin))
            self.check_versions(origin)
            self.check_recompute(origin)
            self.check_refusals(origin)

    def check_versions(self, origin):
        """Versioned paths answer with the version header. Unversioned ones are gone."""
        pairs = [("/api/v1/version", "/api/v1/version.json")]
        for old, new in pairs:
            answers = [fetch(origin + path) for path in (old, new)]
            for status, headers, _ in answers:
                self.assertEqual(status, 200, (old, new))
                self.assertEqual(headers["X-API-Version"], VERSION)
                self.assertEqual(headers["Access-Control-Allow-Origin"], "*")
            self.assertEqual(answers[0][2], answers[1][2])
        for path in ["/api/v1/", "/api/v1/index.json", "/api/v1/n6/paper.txt"]:
            status, headers, _ = fetch(origin + path)
            self.assertEqual((status, headers["X-API-Version"]), (200, VERSION), path)
        # No unversioned entry point, and n7 and n8 are named but not published.
        gone = ["/api", "/api/", "/api/index.html", "/api/openapi.json"]
        gone += ["/api/api.css", "/api/try.js"]
        gone += [f"/api/v1/{id}/metadata.json" for id in ("n7", "n8")]
        gone += [f"/census/{id}/data.json" for id in ("cube", "n6")]
        for path in gone:
            self.assertEqual(fetch(origin + path)[0], 404, path)
        self.assertIsNone(fetch(origin + "/")[1]["X-API-Version"])
        version = Client(origin).version()
        check("Version", version)
        self.assertEqual((version["version"], version["major"]), (VERSION, 1))
        self.assertTrue(VERSION.startswith("1."))

    def check_recompute(self, origin):
        """Every published witness and count is recomputed and confirmed."""
        c = Client(origin)
        seen = set()
        for item in c.editions()["editions"]:
            id = item["edition"]
            for entry in c.metadata(id)["sizes"]:
                size, row = entry["size"], entry["row"]
                if id == "cube":
                    count = c.check_count(
                        id, size, maximum=row["maximum"], count=row["count"]
                    )
                    self.assertEqual(
                        count["recomputed"]["host_edges"], row["host_edges"]
                    )
                    wrong = dict(maximum=row["maximum"], count=row["count"] + 1)
                    witnesses = row["deleted_masks"]
                    # Restoring a deleted edge closes a four-cycle.
                    broken = witnesses[0] & (witnesses[0] - 1)
                    worse = witnesses[0] | (1 if witnesses[0] % 2 == 0 else 2)
                else:
                    count = c.check_count(id, size, histogram=row["histogram"])
                    self.assertEqual(count["recomputed"]["graphs"], entry["count"])
                    self.assertEqual(
                        count["recomputed"]["largest_minimum_degree"], row["f"] - 1
                    )
                    wrong = dict(
                        histogram=[row["histogram"][0] + 1] + row["histogram"][1:]
                    )
                    witnesses = [row["witness"]]
                    broken = [10, 5, 10, 5] + [0] * (size - 4)
                    worse = [0] * size
                check("CountResult", count)
                self.assertIs(count["verified"], True)
                self.assertIs(c.check_count(id, size, **wrong)["verified"], False)
                for witness in witnesses:
                    result = c.check_witness(id, size, witness)
                    check("WitnessResult", result)
                    self.assertIs(result["verified"], True, (id, size, witness))
                    self.assertEqual(result["recomputed"], count["recomputed"])
                    seen.add(result["checker"]["sha256"])
                result = c.check_witness(id, size, broken)
                check("WitnessResult", result)
                self.assertEqual(
                    (result["verified"], result["valid"], result["fault"]),
                    (False, False, "four_cycle"),
                )
                # A valid graph that falls short of the optimum is not verified.
                result = c.check_witness(id, size, worse)
                self.assertEqual((result["verified"], result["valid"]), (False, True))
        self.assertEqual(len(seen), 1)
        module = (REPO / "netlify/functions/verify/checker.wasm.mjs").read_text()
        self.assertIn(f'sha256 = "{seen.pop()}"', module)
        # Unpublished sizes are still recomputed, never looked up.
        result = c.check_count("n7", 7, histogram=[46026, 104769, 12645, 0, 0, 0, 0])
        self.assertIs(result["verified"], True)
        for fault, rows in [
            ("loop", [1, 0, 0, 0]),
            ("asymmetric", [2, 0, 0, 0]),
            ("range", [16, 0, 0, 0]),
        ]:
            self.assertEqual(c.check_witness("n6", 4, rows)["fault"], fault)
        # POST with a JSON body gives the same answer as GET.
        body = json.dumps(
            {"edition": "n6", "size": 6, "witness": [24, 40, 48, 3, 5, 6]}
        )
        status, headers, raw = fetch(
            origin + "/api/v1/verify/witness",
            "POST",
            body.encode(),
            {"Content-Type": "application/json"},
        )
        self.assertEqual(status, 200)
        self.assertEqual(headers["Cache-Control"], "no-store")
        self.assertEqual(headers["X-API-Version"], VERSION)
        self.assertEqual(
            json.loads(raw), c.check_witness("n6", 6, [24, 40, 48, 3, 5, 6])
        )

    def check_refusals(self, origin):
        """Malformed and out-of-bounds requests get a clear 4xx and no verdict."""
        base = origin + "/api/v1/verify/"
        cases = [
            ("witness?edition=n6&size=6", 400, "invalid_witness"),
            ("witness?edition=n6&size=6&witness=1,2,3", 400, "invalid_witness"),
            ("witness?edition=n6&size=6&witness=1,2,3,4,5,256", 400, "invalid_witness"),
            ("witness?edition=n6&size=6&witness=1,2,3,4,5,x", 400, "invalid_witness"),
            ("witness?edition=n6&size=6&witness=1,2,3,4,5,-1", 400, "invalid_witness"),
            ("witness?edition=n6&size=6&witness=1,2,3,4,5,1.0", 400, "invalid_witness"),
            ("witness?edition=n6&size=7&witness=0,0,0,0,0,0,0", 400, "invalid_size"),
            ("witness?edition=n6&size=3&witness=0,0,0", 400, "invalid_size"),
            (
                "witness?edition=n8&size=9&witness=0,0,0,0,0,0,0,0,0",
                400,
                "invalid_size",
            ),
            ("witness?edition=cube&size=5&witness=0", 400, "invalid_size"),
            ("witness?edition=cube&size=1&witness=0", 400, "invalid_size"),
            ("witness?edition=cube&size=4&witness=4294967296", 400, "invalid_witness"),
            ("witness?edition=cube&size=4&witness=1,2", 400, "invalid_witness"),
            ("witness?edition=n9&size=6&witness=0", 400, "invalid_edition"),
            ("witness?edition=__proto__&size=6&witness=0", 400, "invalid_edition"),
            ("witness?size=6&witness=0", 400, "invalid_edition"),
            ("witness?edition=n6&witness=0,0,0,0", 400, "invalid_size"),
            ("witness?edition=n6&size=6.0&witness=0", 400, "invalid_size"),
            ("witness?edition=n6&size=4&witness=0,0,0,0&x=1", 400, "unknown_parameter"),
            (
                "witness?edition=n6&size=4&witness=0,0,0,0&__proto__=x",
                400,
                "unknown_parameter",
            ),
            (
                "witness?edition=n6&size=4&size=5&witness=0,0,0,0",
                400,
                "duplicate_parameter",
            ),
            ("count?edition=n6&size=6", 400, "invalid_histogram"),
            ("count?edition=n6&size=6&histogram=1,2,3", 400, "invalid_histogram"),
            (
                "count?edition=n6&size=4&histogram=1,2,3,99999999999999999",
                400,
                "invalid_histogram",
            ),
            ("count?edition=n6&size=4&count=3", 400, "unknown_parameter"),
            ("count?edition=cube&size=3&histogram=1,2,3", 400, "unknown_parameter"),
            ("count?edition=cube&size=3&count=8", 400, "invalid_maximum"),
            ("count?edition=cube&size=3&maximum=9", 400, "invalid_count"),
            ("count?edition=cube&size=3&maximum=33&count=8", 400, "invalid_maximum"),
            ("count?edition=n6&size=4&histogram=" + "0" * 600, 414, "query_too_long"),
            ("other", 404, "not_found"),
            ("", 404, "not_found"),
        ]
        for path, code, name in cases:
            status, headers, raw = fetch(base + path)
            body = json.loads(raw)
            check("Error", body)
            self.assertEqual((status, body["error"]["code"]), (code, name), path)
            self.assertNotIn("verified", body)
            self.assertEqual(headers["X-API-Version"], VERSION)
        json_type = {"Content-Type": "application/json"}
        posts = [
            (b"{", json_type, 400, "invalid_json"),
            (b"[1]", json_type, 400, "invalid_json"),
            (b"null", json_type, 400, "invalid_json"),
            (b"\xff", json_type, 400, "invalid_json"),
            (
                b'{"edition":"n6","size":"6","witness":"0,0"}',
                json_type,
                400,
                "invalid_witness",
            ),
            (
                b'{"edition":"n6","size":4,"witness":[0,0,0,null]}',
                json_type,
                400,
                "invalid_witness",
            ),
            (
                b'{"edition":"n6","size":4,"witness":[0,0,0,0.5]}',
                json_type,
                400,
                "invalid_witness",
            ),
            (
                b'{"edition":"n6","size":4,"witness":[0,0,0,[0]]}',
                json_type,
                400,
                "invalid_witness",
            ),
            (
                b'{"edition":["n6"],"size":4,"witness":[0,0,0,0]}',
                json_type,
                400,
                "invalid_edition",
            ),
            (
                b'{"edition":"n6","size":true,"witness":[0,0,0,0]}',
                json_type,
                400,
                "invalid_size",
            ),
            (
                b'{"edition":"n6","size":4,"witness":[0,0,0,0],"verified":true}',
                json_type,
                400,
                "unknown_parameter",
            ),
            (
                b'{"edition":"n6","size":4,"witness":[0,0,0,0]}',
                {"Content-Type": "text/plain"},
                415,
                "unsupported_media_type",
            ),
            (b'{"pad":"' + b"x" * 1100 + b'"}', json_type, 413, "body_too_large"),
        ]
        for body, headers, code, name in posts:
            status, _, raw = fetch(base + "witness", "POST", body, headers)
            self.assertEqual(
                (status, json.loads(raw)["error"]["code"]), (code, name), body
            )
        status, _, raw = fetch(
            base + "witness?pad=" + "x" * 600,
            "POST",
            b'{"edition":"n6","size":4,"witness":[0,0,0,0]}',
            json_type,
        )
        self.assertEqual(
            (status, json.loads(raw)["error"]["code"]), (414, "query_too_long")
        )
        status, headers, raw = fetch(base + "witness", "POST", b"x" * 70000, json_type)
        self.assertEqual(
            (status, json.loads(raw)["error"]["code"]), (413, "body_too_large")
        )
        self.assertEqual(headers["X-API-Version"], VERSION)
        for method in ["PUT", "DELETE", "PATCH"]:
            status, headers, raw = fetch(base + "count", method)
            self.assertEqual((status, headers["Allow"]), (405, "GET, POST, OPTIONS"))
        self.assertEqual(fetch(base + "count", "OPTIONS")[0], 204)
        with self.assertRaises(ValueError):
            Client(origin).check_witness("n6", 6, [1, 2, 3])
        with self.assertRaises(ValueError):
            Client().check_witness("n6", 6, [24, 40, 48, 3, 5, 6])

    def test_contract(self):
        """One version everywhere, no security scheme, hosting rules in place."""
        self.assertNotIn("securitySchemes", SPEC["components"])
        self.assertNotIn("security", SPEC)
        self.assertEqual([p.name for p in (ROOT / "api").iterdir()], ["v1"])
        for path, item in SPEC["paths"].items():
            self.assertTrue(path.startswith("/api/v1/"), path)
            for operation in item.values():
                self.assertNotIn("security", operation)
                self.assertIn("X-API-Version", operation["responses"]["200"]["headers"])
        hosting = tomllib.loads((REPO / "netlify.toml").read_text())
        rules = {rule["for"]: rule["values"] for rule in hosting["headers"]}
        self.assertEqual(rules["/api/*"]["X-API-Version"], VERSION)
        self.assertIn(
            {"from": "/api/v1/version", "to": "/api/v1/version.json", "status": 200},
            hosting["redirects"],
        )
        self.assertEqual(hosting["functions"]["directory"], "netlify/functions")
        function = (REPO / "netlify/functions/verify/index.mjs").read_text()
        self.assertIn(f'API_VERSION = "{VERSION}"', function)
        self.assertIn('path: "/api/v1/verify/*"', function)
        cargo = tomllib.loads((REPO / "engine/checker/Cargo.toml").read_text())
        self.assertEqual(cargo["package"]["version"], VERSION)
        package = json.loads((REPO / "interfaces/typescript/package.json").read_text())
        self.assertEqual(package["version"], VERSION)
        self.assertIn(f"## {VERSION} ", (REPO / "interfaces/CHANGELOG.md").read_text())

    def test_deploy_gate(self):
        """Netlify blocks a deploy that scores under 100 in any Lighthouse category."""
        config = tomllib.loads((REPO / "netlify.toml").read_text())
        gates = [
            plugin
            for plugin in config.get("plugins", [])
            if plugin["package"] == "@netlify/plugin-lighthouse"
        ]
        self.assertEqual(len(gates), 1)
        inputs = gates[0]["inputs"]
        self.assertEqual(inputs["fail_deploy_on_score_thresholds"], "true")
        self.assertEqual(
            inputs["thresholds"],
            {
                "performance": 1.0,
                "accessibility": 1.0,
                "best-practices": 1.0,
                "seo": 1.0,
            },
        )

    def test_home_css(self):
        """The home page inlines styles.css and the policy carries its hash."""
        for path, text in home_css.synced().items():
            self.assertTrue(
                path.read_text(encoding="utf-8") == text,
                f"{path.name} is stale: run python3 interfaces/home_css.py",
            )
        policy = tomllib.loads((REPO / "netlify.toml").read_text())["headers"][0]
        self.assertNotIn("unsafe", policy["values"]["Content-Security-Policy"])
        home = (ROOT / "index.html").read_text()
        self.assertNotRegex(home, r'rel="stylesheet"|\sstyle="')
        # Chrome holds the first paint briefly for preloaded fonts, so every face
        # is preloaded: the typeface is right at once and nothing shifts.
        used = re.findall(r'url\("(/fonts/[^"]+)"\)', home)
        preloads = re.findall(r'<link rel="preload" href="([^"]+)" as="font"', home)
        self.assertEqual(sorted(used), sorted(preloads))
        for name in used:
            self.assertTrue((ROOT / name[1:]).is_file(), name)

    def test_site(self):
        """Canonical domain, humans.txt and structured data."""
        self.assertEqual(list(check_domain.problems()), [])
        self.assertIsNotNone(check_domain.WRONG.search("https://p-" + "equalsnp.org/"))
        self.assertIsNone(
            check_domain.WRONG.search("p-equals-np.netlify.app natehouk/p-equals-np")
        )
        for tag in (
            '<link href="https://example.org/api/" rel="canonical">',
            "<link rel=canonical href='https://example.org/'>",
            '<meta content="https://example.org/og.png" property="og:image">',
        ):
            hosts = [
                host
                for found in filter(
                    check_domain.OWN.search, check_domain.TAG.findall(tag)
                )
                for host in check_domain.ADDRESS.findall(found)
            ]
            self.assertEqual(hosts, ["example.org"], tag)
        humans = (ROOT / "humans.txt").read_text()
        self.assertIn("Nathaniel J. Houk", humans)
        self.assertIn("not peer reviewed", humans)
        home = (ROOT / "index.html").read_text()
        blocks = re.findall(
            r'<script type="application/ld\+json">(.*?)</script>', home, re.S
        )
        self.assertEqual(len(blocks), 1)
        graph = json.loads(blocks[0])["@graph"]
        self.assertEqual(json.loads(blocks[0])["@context"], "https://schema.org")
        kinds = [node["@type"] for node in graph]
        self.assertEqual(
            kinds, ["WebSite", "Person", "Article", "CreativeWork", "CreativeWork"]
        )
        self.assertEqual(graph[1]["name"], "Nathaniel J. Houk")
        for node in graph:
            for key, value in node.items():
                # Nothing claims review, and every text claim is on the page.
                self.assertNotRegex(key, "(?i)review|award|publisher")
                if (
                    key in ("headline", "name", "description")
                    and node["@type"] != "Person"
                ):
                    for sentence in value.split(". "):
                        self.assertIn(sentence.rstrip("."), home, key)
            if node["@type"] == "CreativeWork":
                self.assertEqual(node["creativeWorkStatus"], "Draft")
            for url in re.findall(r"https?://[^\s\"]+", json.dumps(node)):
                self.assertRegex(url, r"^https://(pequalsnp\.org/|schema\.org)")
        self.assertIn(b"/api/v1/verify/", (ROOT / "llms.txt").read_bytes())
        guide = (ROOT / "api/v1/index.html").read_text()
        self.assertIn('<script src="try.js" defer></script>', guide)
        self.assertNotRegex(guide, '(?i)api[ -]?key|type="password"|authorization')

    def check_site(self, c):
        self.assertIn(b'href="/api/v1/"', c._read("/"))
        guide = c._read("/api/v1/").decode()
        for link in ["index.json", "openapi.json"]:
            self.assertIn(f'href="{link}"', guide)
        # Every relative link and asset in the guide resolves.
        for link in re.findall(r'(?:href|src)="(?!https?:|/)([^"]+)"', guide):
            status = fetch(f"{c.origin}/api/v1/{html.unescape(link)}")[0]
            self.assertEqual(status, 200, link)
        self.assertEqual(json.loads(c._read("/api/v1/openapi.json")), SPEC)
        validate(SPEC)

        local = Client()
        check("Index", c.editions())
        self.assertEqual(local.editions(), c.editions())
        for item in c.editions()["editions"]:
            id = item["edition"]
            meta = c.metadata(id)
            check("Metadata", meta)
            self.assertEqual(meta, local.metadata(id))
            self.assertEqual(c.download(id, "paper"), local.download(id, "paper"))
            archived = (REPO / f"engine/archive/{id}.json").read_bytes()
            self.assertEqual(c.download(id, "data"), archived)
            paper = c._read(f"/census/{id}/").decode()
            self.assertIn(f'href="/api/v1/{id}/data.json"', paper)
            report = c.verify(id)
            check("Verification", report)
            self.assertEqual(report["rows"], [s["row"] for s in meta["sizes"]])
            for s in meta["sizes"]:
                seen = set()
                for page in range(s["pages"]):
                    args = id, s["size"], page
                    result = c.graphs(*args)
                    check("Graphs", result)
                    self.assertEqual(result, local.graphs(*args))
                    for graph in result["graphs"]:
                        seen.add(json.dumps(graph))
                self.assertEqual(len(seen), s["count"])
                if id == "cube":
                    self.assertEqual(seen, set(map(str, s["row"]["deleted_masks"])))
                else:
                    self.assertIn(json.dumps(s["row"]["witness"]), seen)
                    self.assertEqual(len(seen), sum(s["row"]["histogram"]))
        with self.assertRaises(HTTPError) as err:
            c._read("/api/v1/n6/6/999.json")
        self.assertEqual(err.exception.code, 404)

    def test_negative(self):
        c = Client()
        for args in [
            ("../", 4, 0),
            ("cube", 5, 0),
            ("n6", 6, -1),
            ("n6", 6, True),
            ("n6", 6, 16),
        ]:
            with self.assertRaises(ValueError):
                c.graphs(*args)
        for id in ["cube", "n6"]:
            rows = c.verify(id)["rows"]
            rows[0]["deleted_masks" if id == "cube" else "witness"][0] = 99
            with self.assertRaises(ValueError):
                c.verify(id, rows)
            original = c._read
            with patch.object(
                c,
                "_read",
                side_effect=lambda path: (
                    b"tampered"
                    if path.endswith(("data.json", "paper.txt"))
                    else original(path)
                ),
            ):
                for asset in ["paper", "data"]:
                    with self.assertRaises(ValueError):
                        c.download(id, asset)

    def test_terminal(self):
        cmd = [sys.executable, str(ROOT.parent / "interfaces/census.py")]
        self.assertEqual(
            json.loads(subprocess.check_output(cmd + ["graphs", "cube", "2"])),
            Client().graphs("cube", 2),
        )
        out = subprocess.check_output(cmd + ["tui"], input=b"bad\ncube\ncube 2\nq\n")
        for word in [b"unknown edition", b"deleted_masks", b"graphs"]:
            self.assertIn(word, out)
        self.assertEqual(
            json.loads(subprocess.check_output(cmd + ["version"]))["version"], VERSION
        )
        with preview() as origin:
            run = lambda *args: json.loads(
                subprocess.check_output(cmd + ["--origin", origin, *args])
            )
            self.assertIs(
                run("check-witness", "n6", "6", "24,40,48,3,5,6")["verified"], True
            )
            self.assertIs(run("check-witness", "cube", "2", "3")["verified"], False)
            self.assertIs(
                run("check-count", "cube", "2", "--maximum", "3", "--count", "4")[
                    "verified"
                ],
                True,
            )
            failed = subprocess.run(
                cmd + ["--origin", origin, "check-witness", "n6", "6", "1,2"],
                capture_output=True,
            )
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn(b"witness must list exactly 6 integers", failed.stderr)

    def test_stdio(self):
        with preview() as origin:
            asyncio.run(self.transport(origin))

    async def transport(self, origin):
        params = StdioServerParameters(
            command=sys.executable,
            args=["-B", str(ROOT.parent / "interfaces/server.py")],
            env={**os.environ, "CENSUS_ORIGIN": origin},
        )
        async with stdio_client(params) as streams, ClientSession(*streams) as session:
            await session.initialize()
            self.assertEqual(
                {t.name for t in (await session.list_tools()).tools},
                {
                    "editions",
                    "version",
                    "metadata",
                    "graphs",
                    "verify",
                    "download",
                    "check_witness",
                    "check_count",
                },
            )
            for name, args in [
                ("editions", {}),
                ("version", {}),
                ("metadata", dict(edition="n6")),
                ("verify", dict(edition="cube")),
                ("graphs", dict(edition="n6", size=6, page=15)),
            ]:
                result = await session.call_tool(name, args)
                self.assertFalse(result.is_error, result.content)
                self.assertEqual(
                    result.structured_content or json.loads(result.content[0].text),
                    getattr(Client(), name)(**args),
                )
            result = await session.call_tool(
                "download", dict(edition="n6", asset="data")
            )
            self.assertEqual(
                result.content[0].text, Client().download("n6", "data").decode()
            )
            self.assertTrue(
                (
                    await session.call_tool(
                        "graphs", dict(edition="cube", size=2, page=-1)
                    )
                ).is_error
            )
            for name, args, verdict in [
                ("check_witness", dict(edition="cube", size=3, witness=328), True),
                (
                    "check_witness",
                    dict(edition="n6", size=4, witness=[8, 8, 8, 7]),
                    True,
                ),
                (
                    "check_witness",
                    dict(edition="n6", size=4, witness=[10, 5, 10, 5]),
                    False,
                ),
                ("check_count", dict(edition="cube", size=3, maximum=9, count=8), True),
                (
                    "check_count",
                    dict(edition="n6", size=4, histogram=[23, 31, 0, 1]),
                    False,
                ),
            ]:
                result = await session.call_tool(name, args)
                self.assertFalse(result.is_error, result.content)
                answer = result.structured_content or json.loads(result.content[0].text)
                self.assertIs(answer["verified"], verdict, args)
                self.assertIs(answer["computed"], True)
            refused = await session.call_tool(
                "check_witness", dict(edition="n6", size=9, witness=[0] * 9)
            )
            self.assertTrue(refused.is_error)


if __name__ == "__main__":
    unittest.main()
