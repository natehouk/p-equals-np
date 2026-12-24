"""Read-only finite census client, CLI and line-oriented terminal browser."""

import argparse
import hashlib
import json
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import build_opener, HTTPRedirectHandler

SITE = "https://pequalsnp.org"
ROOT = Path(__file__).resolve().parents[1] / "public"
IDS = ("cube", "n6", "n7", "n8")
LIMIT = 65536
# This client speaks major version 1 only. A breaking change gets /api/v2.
MAJOR = 1
API = f"/api/v{MAJOR}/"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Client:
    def __init__(self, origin=None):
        """Use checked-in snapshots by default. Origin is trusted operator configuration."""
        self.origin = origin

    def _read(self, path):
        if self.origin:
            try:
                response = build_opener(NoRedirect).open(self.origin + path, timeout=8)
            except HTTPError as error:
                if not path.startswith(API + "verify/"):
                    raise
                response = error  # refusals carry a JSON explanation
            with response:
                served = response.headers.get("X-API-Version")
                if served and served.split(".")[0] != str(MAJOR):
                    raise ValueError("server speaks another major version")
                raw = response.read(LIMIT + 1)
        else:
            with (
                ROOT / path.lstrip("/") / ("index.html" if path.endswith("/") else "")
            ).open("rb") as f:
                raw = f.read(LIMIT + 1)
        if len(raw) > LIMIT:
            raise ValueError("oversized response")
        return raw

    def _json(self, path):
        obj = json.loads(self._read(API + path))
        if type(obj) != dict:
            raise ValueError("expected object")
        return obj

    def editions(self):
        return self._json("index.json")

    def version(self):
        result = self._json("version.json")
        if result["major"] != MAJOR:
            raise ValueError("wrong major version")
        return result

    def metadata(self, edition):
        if edition not in IDS:
            raise ValueError("unknown edition")
        result = self._json(edition + "/metadata.json")
        if result["edition"] != edition:
            raise ValueError("wrong edition")
        return result

    def graphs(self, edition, size, page=0):
        if type(size) != int or type(page) != int or not 0 <= page < 524288:
            raise ValueError("invalid page or size")
        info = self.metadata(edition)
        if not any(r["size"] == size and page < r["pages"] for r in info["sizes"]):
            raise ValueError("unpublished size or page")
        result = self._json(f"{edition}/{size}/{page}.json")
        if (result["edition"], result["size"], result["page"]) != (
            edition,
            size,
            page,
        ) or not 1 <= len(result["graphs"]) <= 512:
            raise ValueError("wrong graph page")
        return result

    def download(self, edition, asset):
        if asset not in ("data", "paper"):
            raise ValueError("unknown asset")
        expected = self.metadata(edition)[asset]
        raw = self._read(
            f"{API}{edition}/{'data.json' if asset == 'data' else 'paper.txt'}"
        )
        if expected != {"sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)}:
            raise ValueError("checksum mismatch")
        return raw

    def verify(self, edition, candidate=None):
        """Compare complete rows with the offline audit snapshot."""
        data = json.loads(self.download(edition, "data"))
        report = self._json(edition + "/verification.json")
        expected = json.dumps(report["rows"], sort_keys=True)
        if (
            report["edition"] != edition
            or report["verified"] is not True
            or report["data"] != self.metadata(edition)["data"]
            or expected != json.dumps(data["rows"], sort_keys=True)
            or (
                candidate is not None
                and expected != json.dumps(candidate, sort_keys=True)
            )
        ):
            raise ValueError("verification mismatch")
        return report

    def recompute(self, kind, edition, size, **claim):
        """Ask the origin to recompute a witness or count check during the request.

        Needs an origin: the checker runs in the hosted function or in
        `node interfaces/serve.mjs`. Offline, use the Rust engine instead.
        The result's `verified` is the verdict. Refusals raise ValueError.
        """
        if not self.origin:
            raise ValueError("recomputation needs an origin")
        if kind not in ("witness", "count") or edition not in IDS:
            raise ValueError("unknown kind or edition")
        if type(size) != int:
            raise ValueError("invalid size")
        query = {"edition": edition, "size": size}
        for name, value in claim.items():
            if value is None:
                continue
            items = value if type(value) == list else [value]
            if not items or any(type(x) != int or x < 0 for x in items):
                raise ValueError("invalid " + name)
            query[name] = ",".join(map(str, items))
        result = self._json(f"verify/{kind}?{urlencode(query)}")
        if "error" in result:
            raise ValueError(result["error"]["message"])
        if (
            result["computed"] is not True
            or (result["kind"], result["edition"], result["size"])
            != (kind, edition, size)
            or type(result["verified"]) != bool
        ):
            raise ValueError("wrong recomputation result")
        return result

    def check_witness(self, edition, size, witness):
        return self.recompute("witness", edition, size, witness=witness)

    def check_count(self, edition, size, histogram=None, maximum=None, count=None):
        return self.recompute(
            "count", edition, size, histogram=histogram, maximum=maximum, count=count
        )


def browse(client):
    """Line-mode TUI, also usable on terminals without cursor control."""
    names = [entry["edition"] for entry in client.editions()["editions"]]
    while True:
        print("Graph census |", *names)
        try:
            line = input("edition [size [page]] or q > ").split()
            if line == ["q"]:
                return
            if len(line) == 1:
                result = client.metadata(line[0])
                print("size     graphs     pages    witness / deleted_masks")
                for entry in result["sizes"]:
                    row = entry["row"]
                    print(
                        f"{entry['size']:4} {entry['count']:10} {entry['pages']:9}    {row.get('witness', row.get('deleted_masks'))}"
                    )
            elif len(line) in (2, 3):
                result = client.graphs(line[0], *map(int, line[1:]))
                graphs = result["graphs"]
                for start in range(0, len(graphs), 12):
                    print("graphs | page", result["page"])
                    for i, g in enumerate(graphs[start : start + 12], start):
                        print(f"{i:3}  {json.dumps(g)}")
                    if start + 12 < len(graphs) and input(
                        "Enter for more, b to go back > "
                    ):
                        break
            else:
                raise ValueError("invalid command")
        except EOFError:
            return
        except (ValueError, OSError) as exc:
            print(str(exc))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--online", action="store_true", help="read " + SITE)
    parser.add_argument("--origin", help="trusted origin, for example a local preview")
    sub = parser.add_subparsers(dest="action", required=True)
    numbers = lambda text: [int(x) for x in text.split(",")]
    for name in (
        "editions",
        "version",
        "metadata",
        "graphs",
        "verify",
        "paper",
        "data",
        "check-witness",
        "check-count",
        "tui",
    ):
        p = sub.add_parser(name)
        if name not in ("editions", "version", "tui"):
            p.add_argument("edition", choices=IDS)
        if name in ("graphs", "check-witness", "check-count"):
            p.add_argument("size", type=int)
        if name == "graphs":
            p.add_argument("page", type=int, nargs="?", default=0)
        if name == "check-witness":
            p.add_argument(
                "witness", type=numbers, help="rows 24,40,48,3,5,6 or a mask"
            )
        if name == "check-count":
            p.add_argument("--histogram", type=numbers)
            p.add_argument("--maximum", type=int)
            p.add_argument("--count", type=int)
    args = vars(parser.parse_args())
    online = args.pop("online")
    client = Client(args.pop("origin") or (SITE if online else None))
    action = args.pop("action").replace("-", "_")
    if action == "check_witness" and args["edition"] == "cube":
        args["witness"] = args["witness"][0] if len(args["witness"]) == 1 else -1
    try:
        if action == "tui":
            return browse(client)
        if action in ("paper", "data"):
            sys.stdout.buffer.write(client.download(args["edition"], action))
        else:
            print(json.dumps(getattr(client, action)(**args)))
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
