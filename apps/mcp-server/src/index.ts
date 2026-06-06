/**
 * AgentFirst MCP server — SKELETON / placeholder.
 *
 * This is a minimal Bun HTTP service so the Docker image and CI build are real and
 * verifiable today. Replace this file with the ported mcp-use app (MCP tools + the 3D
 * shirt widget) per `docs/HANDOFF.md`. Keep it Bun-runnable so the Dockerfile stays valid.
 */
const port = Number(process.env.MCP_PORT ?? 3001);

const server = Bun.serve({
  port,
  hostname: "0.0.0.0", // bind all interfaces so it's reachable from outside the container
  fetch(req) {
    const { pathname } = new URL(req.url);

    if (pathname === "/health") {
      return Response.json({ ok: true, service: "agentfirst-mcp", version: "0.1.0" });
    }

    if (pathname === "/mcp") {
      return Response.json(
        { error: "not_implemented", note: "MCP endpoint not wired yet — see docs/HANDOFF.md" },
        { status: 501 },
      );
    }

    return new Response("AgentFirst MCP server (skeleton). Try GET /health.\n", {
      headers: { "content-type": "text/plain" },
    });
  },
});

console.log(`[agentfirst-mcp] listening on http://${server.hostname}:${server.port}`);
