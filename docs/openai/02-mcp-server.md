# MCP Server — Defining the Server, Tools & Resources

> **Sources:**
> - https://developers.openai.com/apps-sdk/build/mcp-server (Set up your server)
> - https://developers.openai.com/apps-sdk/concepts/mcp-server (concepts)
> - https://developers.openai.com/apps-sdk/plan/tools (Define tools)
> **Fetched:** 2026-06-05

The MCP server is the backend that defines tools and resources, and returns tool responses. Build with the TypeScript SDK (`@modelcontextprotocol/sdk` + `@modelcontextprotocol/ext-apps` helpers) or the Python SDK (`pip install mcp`, FastMCP/FastAPI).

## Create the server

```typescript
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";

const server = new McpServer(
  { name: "kanban-server", version: "1.0.0" },
  {
    instructions: "Cross-tool guidance here. Keep first 512 chars self-contained.",
  }
);
```

`instructions` is optional server-wide guidance returned at initialization (cross-tool workflows, constraints, rate limits). Keep the first 512 chars self-contained.

## Register a component resource (the UI template)

UI bundles are exposed as MCP resources with the MIME type `text/html;profile=mcp-app` (exported as `RESOURCE_MIME_TYPE`). The HTML inlines your bundled JS/CSS.

```typescript
import {
  registerAppResource,
  RESOURCE_MIME_TYPE,
} from "@modelcontextprotocol/ext-apps/server";
import { readFileSync } from "node:fs";

const HTML = readFileSync("web/dist/kanban.js", "utf8");
const CSS = readFileSync("web/dist/kanban.css", "utf8");

registerAppResource(
  server,
  "kanban-widget",
  "ui://widget/kanban-board.html",
  {},
  async () => ({
    contents: [
      {
        uri: "ui://widget/kanban-board.html",
        mimeType: RESOURCE_MIME_TYPE,
        text: `
<div id="kanban-root"></div>
<style>${CSS}</style>
<script type="module">${HTML}</script>
        `.trim(),
        _meta: {
          ui: {
            prefersBorder: true,
            domain: "https://myapp.example.com",
            csp: {
              connectDomains: ["https://api.myapp.example.com"],
              resourceDomains: ["https://*.oaistatic.com"],
              frameDomains: ["https://*.example-embed.com"],
            },
          },
        },
      },
    ],
  })
);
```

**Cache busting:** version the template URI when shipping breaking UI changes, and update every reference (the `registerAppResource` URI, the tool descriptor's `_meta.ui.resourceUri`, and `contents[].uri`).

```typescript
// Old
contents: [{ uri: "ui://widget/kanban-board.html" }];
// New
contents: [{ uri: "ui://widget/kanban-board-v2.html" }];
```

## Register a tool

Use `registerAppTool` with Zod schemas for input and output. Point at the component via `_meta.ui.resourceUri`.

```typescript
import { registerAppTool } from "@modelcontextprotocol/ext-apps/server";
import { z } from "zod";

registerAppTool(
  server,
  "kanban-board",
  {
    title: "Show Kanban Board",
    inputSchema: { workspace: z.string() },
    outputSchema: {
      columns: z.array(
        z.object({
          id: z.string(),
          title: z.string(),
          tasks: z.array(
            z.object({
              id: z.string(),
              title: z.string(),
              status: z.string(),
            })
          ),
        })
      ),
    },
    _meta: {
      ui: { resourceUri: "ui://widget/kanban-board.html" },
      // ChatGPT extension (optional):
      // "openai/toolInvocation/invoking": "Preparing the board…",
      // "openai/toolInvocation/invoked": "Board ready.",
    },
  },
  async ({ workspace }) => {
    const board = await loadBoard(workspace);
    return {
      structuredContent: board.summary,
      content: [{ type: "text", text: `Showing board ${workspace}` }],
      _meta: board.details,
    };
  }
);
```

## Tool descriptor fields

| Field | Meaning |
|-------|---------|
| `name` | Machine-readable identifier (action-oriented, unique, e.g. `fetch_board`) |
| `title` | Human-readable label |
| `description` | "Use this when…" context the model uses for selection/discovery |
| `inputSchema` | Zod shape / Standard Schema for arguments |
| `outputSchema` | Shape of the returned `structuredContent` |
| `_meta.ui.resourceUri` | Template URI to render (MCP Apps standard) |
| `_meta["openai/outputTemplate"]` | ChatGPT-honored alias for the template URI |
| `_meta.ui.visibility` | Restrict callable contexts: `["model"]`, `["app"]`, or `["model","app"]` |
| `annotations` | Tool impact hints (below) |

**Annotations** (model-side guardrails):

- `readOnlyHint: true` — retrieval only, doesn't mutate state.
- `openWorldHint: false` — bounded target (`true` = publishes externally).
- `destructiveHint: false` — no irreversible side effects (deletes/overwrites).

```typescript
{
  name: "update_task",
  title: "Update task",
  annotations: {
    readOnlyHint: false,
    openWorldHint: false,
    destructiveHint: false
  }
}
```

**Tool design principles:** one job per tool; explicit inputs (names, types, enums); predictable outputs with machine-readable IDs for follow-up calls. Each prompt should map to exactly one tool; descriptions should help the model select your connector and prevent unintended discovery.

## Response payloads — `structuredContent` vs `content` vs `_meta`

Every tool handler returns three sibling fields:

```typescript
async function loadKanbanBoard(workspace: string) {
  const tasks = await db.fetchTasks(workspace);
  return {
    structuredContent: {
      columns: ["todo", "in-progress", "done"].map((status) => ({
        id: status,
        title: status.replace("-", " "),
        tasks: tasks
          .filter((task) => task.status === status)
          .slice(0, 5),
      })),
    },
    content: [
      {
        type: "text",
        text: "Here's the latest snapshot. Drag cards in the widget to update status.",
      },
    ],
    _meta: {
      tasksById: Object.fromEntries(
        tasks.map((task) => [task.id, task])
      ),
      lastSyncedAt: new Date().toISOString(),
    },
  };
}
```

- **`structuredContent`** — concise JSON; the **model reads this** and the **widget uses it**. Keep it trimmed; oversized payloads degrade performance. User-visible.
- **`content`** — optional narration (Markdown/plaintext) for the model's response.
- **`_meta`** — large/sensitive data **exclusively for the widget**; the model never sees it.

## Decoupled data + render tools

Separate data processing from rendering to avoid unnecessary re-renders/remounts:

- **Data tools** — fetch/compute and return tool results *without* a widget template.
- **Render tools** — take prepared data and return the widget template. Only render tools include `_meta["openai/outputTemplate"]` (and `_meta.ui.resourceUri`).

Call the data tool first, then the render tool.

## Minimal end-to-end server

```typescript
import {
  registerAppResource,
  registerAppTool,
  RESOURCE_MIME_TYPE,
} from "@modelcontextprotocol/ext-apps/server";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";

const server = new McpServer({
  name: "hello-world",
  version: "1.0.0",
});

registerAppResource(
  server,
  "hello",
  "ui://widget/hello.html",
  {},
  async () => ({
    contents: [
      {
        uri: "ui://widget/hello.html",
        mimeType: RESOURCE_MIME_TYPE,
        text: `
<div id="root"></div>
<script type="module" src="https://example.com/hello-widget.js"></script>
        `.trim(),
      },
    ],
  })
);

registerAppTool(
  server,
  "hello_widget",
  {
    title: "Show hello widget",
    inputSchema: { name: z.string() },
    outputSchema: { message: z.string() },
    _meta: { ui: { resourceUri: "ui://widget/hello.html" } },
  },
  async ({ name }) => ({
    structuredContent: { message: `Hello ${name}!` },
    content: [{ type: "text", text: `Greeting ${name}` }],
    _meta: {},
  })
);
```

## File parameters (ChatGPT extension)

Declare file inputs with `_meta["openai/fileParams"]`; references use snake_case (`download_url`, `file_id`, `mime_type`, `file_name`).

```typescript
import { z } from "zod";

const imageFileSchema = z.object({
  download_url: z.string(),
  file_id: z.string(),
  mime_type: z.string().optional(),
  file_name: z.string().optional(),
});

registerAppTool(
  server,
  "process_image",
  {
    title: "process_image",
    description: "Processes an image",
    inputSchema: { imageToProcess: imageFileSchema },
    outputSchema: {
      download_url: z.string(),
      file_id: z.string(),
      mime_type: z.string().optional(),
      file_name: z.string().optional(),
    },
    _meta: {
      ui: { resourceUri: "ui://widget/widget.html" },
      "openai/fileParams": ["imageToProcess"],
    },
  },
  async ({ imageToProcess }) => {
    return {
      content: [],
      structuredContent: {
        download_url: imageToProcess.download_url,
        file_id: imageToProcess.file_id,
        mime_type: imageToProcess.mime_type,
        file_name: imageToProcess.file_name,
      },
    };
  }
);
```

## Company knowledge compatibility

Apps exposing read-only `search` and `fetch` tools matching the MCP schemas become company-knowledge sources (Business/Enterprise/Edu). Return canonical `url` values for citations.

**Search result shape:**

```typescript
{
  structuredContent: {
    results: [
      { id: "doc-1", title: "Human-readable title", url: "https://example.com" }
    ]
  },
  content: [
    {
      type: "text",
      text: "{\"results\":[{\"id\":\"doc-1\",\"title\":\"Human-readable title\",\"url\":\"https://example.com\"}]}"
    }
  ]
}
```

**Fetch result shape:**

```typescript
{
  structuredContent: {
    id: "doc-1",
    title: "Human-readable title",
    text: "Full text of the document",
    url: "https://example.com",
    metadata: { source: "optional key/value pairs" }
  },
  content: [
    {
      type: "text",
      text: "{\"id\":\"doc-1\",\"title\":\"Human-readable title\",\"text\":\"Full text of the document\",\"url\":\"https://example.com\",\"metadata\":{\"source\":\"optional key/value pairs\"}}"
    }
  ]
}
```

## Transport

Transport-agnostic: **SSE** or **Streamable HTTP** — **Streamable HTTP recommended**. Serve the MCP endpoint at `/mcp` over HTTPS. The official SDKs (Python, TypeScript) and the **MCP Inspector** (mirrors ChatGPT's widget runtime) help during development.

## Server best practices

- Keep tool handlers **idempotent** (the model may retry).
- Trim `structuredContent` to what the model needs.
- Never embed secrets in responses; enforce auth server-side.
- Set accurate annotation hints (`readOnlyHint`, `openWorldHint`, `destructiveHint`).
- Use CSP metadata to declare allowed domains.
- Cache-bust template URIs on breaking UI changes.
- Use `_meta` exclusively for widget-only data; `structuredContent` is user-visible.
