"""Local MCP stdio server. No network or user-selected paths."""

from typing import Literal
from mcp.server.mcpserver import MCPServer
from pydantic import StrictInt
from census import Client

server = MCPServer("Finite graph census")
client = Client()
Edition = Literal["cube", "n6", "n7", "n8"]


@server.tool()
def editions() -> dict:
    """List published editions and Erdős problem numbers."""
    return client.editions()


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
    """Check the download against the independent Rust audit snapshot."""
    return client.verify(edition)


@server.tool()
def download(edition: Edition, asset: Literal["paper", "data"]) -> str:
    """Return checksum-checked HTML or JSON as inert text."""
    return client.download(edition, asset).decode()


if __name__ == "__main__":
    server.run(transport="stdio")
