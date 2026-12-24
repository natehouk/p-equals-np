"""Local MCP stdio server. No user-selected URLs or paths.

Reads come from the checked-in snapshots. Only check_witness and check_count
use the network: they ask the fixed site, or the operator's CENSUS_ORIGIN,
to recompute during the request.
"""

import os
from typing import Literal
from mcp.server.mcpserver import MCPServer
from pydantic import StrictInt
from census import Client, SITE

server = MCPServer("Finite graph census")
client = Client()
remote = Client(os.environ.get("CENSUS_ORIGIN") or SITE)
Edition = Literal["cube", "n6", "n7", "n8"]


@server.tool()
def editions() -> dict:
    """List published editions and Erdős problem numbers."""
    return client.editions()


@server.tool()
def version() -> dict:
    """Get the API version, policy and changelog links of the local snapshot."""
    return client.version()


@server.tool()
def metadata(edition: Edition) -> dict:
    """Get sizes, counts, encoding, checksums and witnesses."""
    return client.metadata(edition)


@server.tool()
def graphs(edition: Edition, size: StrictInt, page: StrictInt = 0) -> dict:
    """Get up to 512 labelled graphs by order or cube dimension and zero-based page."""
    return client.graphs(edition, size, page)


@server.tool()
def verify(edition: Edition) -> dict:
    """Check the download against the stored Rust audit snapshot. Nothing is recomputed."""
    return client.verify(edition)


@server.tool()
def check_witness(
    edition: Edition, size: StrictInt, witness: list[StrictInt] | StrictInt
) -> dict:
    """Recompute now, over the network: is this a C4-free graph attaining the optimum?

    Witness is adjacency rows for n6, n7, n8 or one deletion mask for cube.
    Read `verified` for the verdict and `recomputed` for the fresh enumeration.
    """
    return remote.check_witness(edition, size, witness)


@server.tool()
def check_count(
    edition: Edition,
    size: StrictInt,
    histogram: list[StrictInt] | None = None,
    maximum: StrictInt | None = None,
    count: StrictInt | None = None,
) -> dict:
    """Recompute now, over the network: does a fresh enumeration give these counts?

    Give histogram for n6, n7, n8. Give maximum and count for cube.
    """
    return remote.check_count(edition, size, histogram, maximum, count)


@server.tool()
def download(edition: Edition, asset: Literal["paper", "data"]) -> str:
    """Return checksum-checked HTML or JSON as inert text."""
    return client.download(edition, asset).decode()


if __name__ == "__main__":
    server.run(transport="stdio")
