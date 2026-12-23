import asyncio, json, sys, subprocess, threading, unittest
from functools import partial
from http.server import HTTPServer, SimpleHTTPRequestHandler
from urllib.error import HTTPError
from unittest.mock import patch
from jsonschema import Draft202012Validator
from openapi_spec_validator import validate
from mcp import ClientSession, StdioServerParameters, stdio_client
from census import Client, ROOT


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


class Tests(unittest.TestCase):
    def test_preview(self):
        with HTTPServer(("127.0.0.1", 0), partial(Quiet, directory=str(ROOT))) as http:
            thread = threading.Thread(target=http.serve_forever)
            thread.start()
            try:
                self.check_site(Client("http://127.0.0.1:" + str(http.server_port)))
            finally:
                http.shutdown()
                thread.join()

    def check_site(self, c):
        self.assertIn(b'href="/api/"', c._read("/"))
        self.assertIn(b"openapi.json", c._read("/api/"))
        spec = json.loads(c._read("/api/openapi.json"))
        validate(spec)

        def check(name, value):
            Draft202012Validator(
                {
                    "components": spec["components"],
                    "$ref": "#/components/schemas/" + name,
                }
            ).validate(value)

        local = Client()
        check("Index", c.editions())
        self.assertEqual(local.editions(), c.editions())
        for item in c.editions()["editions"]:
            id = item["edition"]
            meta = c.metadata(id)
            check("Metadata", meta)
            self.assertEqual(meta, local.metadata(id))
            self.assertEqual(c.download(id, "paper"), local.download(id, "paper"))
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

    def test_stdio(self):
        asyncio.run(self.transport())

    async def transport(self):
        params = StdioServerParameters(
            command=sys.executable,
            args=["-B", str(ROOT.parent / "interfaces/server.py")],
        )
        async with stdio_client(params) as streams, ClientSession(*streams) as session:
            await session.initialize()
            self.assertEqual(
                {t.name for t in (await session.list_tools()).tools},
                {"editions", "metadata", "graphs", "verify", "download"},
            )
            for name, args in [
                ("editions", {}),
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


if __name__ == "__main__":
    unittest.main()
