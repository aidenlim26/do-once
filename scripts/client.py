"""A real, short-lived SDK client. Standard input carries synthetic test steps."""

import asyncio
import json
import sys
from pathlib import Path

# The offline kit carries its own client SDK as well as the two server packages.
lib = Path(__file__).resolve().parents[1] / "server" / "lib"
if lib.is_dir():
    sys.path.insert(0, str(lib))
from mcp import ClientSession, StdioServerParameters  # noqa: E402
from mcp.client.stdio import stdio_client  # noqa: E402


async def run(job):
    params = StdioServerParameters(
        command=job.get("command", sys.executable),
        args=job.get("args", ["-B", "-m", "doonce.server"]),
        cwd=job.get("cwd"),
        env={
            "DOONCE_TEST_DIR": job["directory"],
            "DOONCE_CLIENT": job.get("adapter", job["client"]),
            "PATH": "/usr/bin:/bin",
        },
    )
    async with stdio_client(params) as streams, ClientSession(*streams) as session:
        init = await session.initialize()
        listing = await session.list_tools()
        tools = [t.model_dump(mode="json", exclude_none=True) for t in listing.tools]
        out = {
            "client": job["client"],
            "protocol": init.protocolVersion,
            "tools": tools if job.get("schemas") else [t["name"] for t in tools],
            "calls": [],
        }
        for name, args in job["steps"]:
            result = await session.call_tool(name, args)
            if result.isError:
                raise RuntimeError(result.content)
            out["calls"].append(result.structuredContent)
        return out


if __name__ == "__main__":
    print(json.dumps(asyncio.run(run(json.load(sys.stdin)))))
