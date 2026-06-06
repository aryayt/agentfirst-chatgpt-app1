# syntax=docker/dockerfile:1
#
# Lightweight, multi-stage build for the AgentFirst MCP server (Bun).
# Same playbook as the "1.2GB -> 78MB" walkthrough, adapted to Bun:
#   slim base · .dockerignore · multi-stage · prod-only (bundled) · distroless runtime.
#
#   docker build -t agentfirst-mcp .
#   docker run --rm -p 3001:3001 --env-file .env agentfirst-mcp
#
# The server is bundled to a single self-contained file, so the runtime image ships
# ONLY that bundle — no source, no dev deps, no node_modules.

# ---- builder ---------------------------------------------------------------
FROM oven/bun:1 AS builder
WORKDIR /app

# Manifests first → the install layer is cached until dependencies change (fast rebuilds).
COPY package.json bun.lock ./
COPY apps/mcp-server/package.json ./apps/mcp-server/
COPY apps/web/package.json ./apps/web/
RUN bun install --frozen-lockfile

# Source, then bundle the server (deps are inlined by the bundler).
COPY apps/mcp-server ./apps/mcp-server
RUN cd apps/mcp-server && bun run build

# ---- runtime (distroless: no shell, no package manager, non-root) ----------
FROM oven/bun:1-distroless AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    MCP_PORT=3001
COPY --from=builder /app/apps/mcp-server/dist ./dist
EXPOSE 3001
# The distroless image's entrypoint is already `bun`, so we just pass the script.
CMD ["dist/index.js"]
