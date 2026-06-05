# Components / Widgets — UI, the `window.openai` API & the MCP Apps Bridge

> **Sources:**
> - https://developers.openai.com/apps-sdk/build/chatgpt-ui (Build your ChatGPT UI)
> - https://developers.openai.com/apps-sdk/build/state-management (Manage state)
> **Fetched:** 2026-06-05

Custom UI components turn structured tool results into human-friendly interfaces. They run in an **iframe** inside ChatGPT, communicate via the **MCP Apps bridge** (JSON-RPC 2.0 over `postMessage`), and render inline with the conversation.

## The MCP Apps bridge (transport)

- **Transport:** JSON-RPC 2.0 over `postMessage`.
- **Tool I/O:** `ui/notifications/tool-input`, `ui/notifications/tool-result`.
- **Tool calls:** `tools/call`.
- **Messaging:** `ui/message`, `ui/update-model-context`.

### Receiving tool results (vanilla)

```javascript
window.addEventListener(
  "message",
  (event) => {
    if (event.source !== window.parent) return;
    const message = event.data;
    if (!message || message.jsonrpc !== "2.0") return;
    if (message.method !== "ui/notifications/tool-result") return;

    const toolResult = message.params;
    const data = toolResult?.structuredContent;
    // Update UI from `data`.
  },
  { passive: true }
);
```

Tool results arrive as:

```json
{
  "jsonrpc": "2.0",
  "method": "ui/notifications/tool-result",
  "params": {
    "content": [],
    "structuredContent": { "tasks": [] }
  }
}
```

### Calling a tool from the UI

```javascript
window.parent.postMessage(
  {
    jsonrpc: "2.0",
    method: "tools/call",
    params: {
      name: "tool_name",
      arguments: { arg1: "value" }
    }
  },
  "*"
);
```

### Sending a follow-up user message

```javascript
window.parent.postMessage(
  {
    jsonrpc: "2.0",
    method: "ui/message",
    params: {
      role: "user",
      content: [
        { type: "text", text: "Draft a tasting itinerary for my picks." },
      ],
    },
  },
  "*"
);
```

### Updating model context

```javascript
// Requires a JSON-RPC request/response helper.
await rpcRequest("ui/update-model-context", {
  content: [{ type: "text", text: "User selected 3 items." }],
});
```

## How a tool references its component

The tool descriptor points at the resource template. Only **render** tools include the template; for MCP Apps compatibility set `_meta.ui.resourceUri`, and ChatGPT also honors `_meta["openai/outputTemplate"]`.

```javascript
server.registerTool(
  "render_dice_widget",
  {
    title: "Render dice widget",
    description:
      "Render the dice widget from roll data. First call roll_dice, then pass its sides and value to this tool.",
    inputSchema: {
      sides: z.number().int().min(2),
      value: z.number().int().min(1),
    },
    outputSchema: {
      sides: z.number().int().min(2),
      value: z.number().int().min(1),
    },
    _meta: {
      ui: { resourceUri: TEMPLATE_URI },
      "openai/outputTemplate": TEMPLATE_URI,
      "openai/toolInvocation/invoking": "Rendering…",
      "openai/toolInvocation/invoked": "Rendered.",
    },
  },
  async ({ sides, value }) => ({
    structuredContent: { sides, value },
    content: [
      { type: "text", text: `Showing a ${sides}-sided roll: ${value}.` },
    ],
  })
);
```

## The `window.openai` API surface

`window.openai` is the Apps SDK compatibility layer plus ChatGPT-only extensions. Use the MCP Apps `postMessage` standard by default; add `window.openai` extensions only when needed, with feature detection.

### Core properties

| Property | Meaning |
|----------|---------|
| `toolInput` | Current tool input parameters |
| `toolOutput` | Current tool output / `structuredContent` |
| `widgetState` | The component's persistent state object |
| `theme` | `"light"` or `"dark"` |
| `displayMode` | `"inline"`, `"pip"`, or `"fullscreen"` |
| `maxHeight` | Container height in pixels |
| `locale` | User's locale, e.g. `"en-US"` |
| `safeArea` | Safe-area insets `{ top, bottom, left, right }` |

### Methods

**`callTool(toolName, arguments)`** — call a tool from the widget:

```javascript
const result = await window.openai?.callTool?.("roll_dice", { sides: 6 });
if (result?.structuredContent) {
  // Handle result
}
```

**`setWidgetState(state)`** — persist UI state (see "State management" below).

**`requestDisplayMode({ mode })`** — request a layout change. Modes: `"inline"`, `"pip"`, `"fullscreen"`. On mobile, `"pip"` may coerce to `"fullscreen"`.

```javascript
await window.openai?.requestDisplayMode({ mode: "fullscreen" });
```

**`requestClose()`** — close the widget from the UI:

```javascript
window.openai.requestClose();
```

**`requestModal({ template? })`** — open a host-controlled modal:

```javascript
await window.openai.requestModal({ template: "ui://widget/checkout.html" });
```

**`uploadFile(file, { library? })`** — upload a file, returns `fileId`:

```javascript
const { fileId } = await window.openai.uploadFile(file, { library: true });
```

**`selectFiles()`** — let users pick from ChatGPT's file library:

```javascript
if (!window.openai?.selectFiles) {
  return [];
}
const files = await window.openai.selectFiles();
// [{ fileId, fileName, mimeType }]
```

**`getFileDownloadUrl({ fileId })`** — temporary download URL:

```javascript
const { downloadUrl } = await window.openai.getFileDownloadUrl({ fileId });
imageElement.src = downloadUrl;
```

**`openExternal(url)`** — open an external URL with return support.

### Global change events

The host fires a custom event when its state changes:

```javascript
window.addEventListener(
  "openai:set_globals",
  (event) => {
    const { globals } = event.detail;
    // globals.toolOutput, globals.displayMode, globals.theme, etc.
  },
  { passive: true }
);
```

`openai:set_globals` fires when: tool input/output changes, display mode changes, theme toggles, or safe-area insets update.

### `useOpenAiGlobal` React helper

```javascript
export function useOpenAiGlobal<K extends keyof WebplusGlobals>(
  key: K
): WebplusGlobals[K] {
  return useSyncExternalStore(
    (onChange) => {
      const handleSetGlobal = (event: SetGlobalsEvent) => {
        const value = event.detail.globals[key];
        if (value === undefined) {
          return;
        }
        onChange();
      };
      window.addEventListener(SET_GLOBALS_EVENT_TYPE, handleSetGlobal, {
        passive: true,
      });
      return () => {
        window.removeEventListener(SET_GLOBALS_EVENT_TYPE, handleSetGlobal);
      };
    },
    () => window.openai[key]
  );
}
```

## State management

State falls into three buckets: **business data** (server-owned, authoritative), **UI state** (widget-owned, ephemeral), and **cross-session state** (backend-stored, durable).

Widgets are **message-scoped** — each response is a fresh instance with its own UI state; reopening a message restores the saved state. Two APIs:

- `window.openai.widgetState` — read the current widget-scoped snapshot.
- `window.openai.setWidgetState(newState)` — write the next snapshot. **Synchronous call, asynchronous persistence** — there's nothing to `await`. Call it immediately after every meaningful UI-state change.

> Widgets do **not** auto re-sync UI state when new server data arrives; they keep UI state and re-apply it when authoritative data refreshes. On load, read `window.openai.widgetState` as a fallback to your initial state.

### React state example

```javascript
import { useWidgetState } from "./use-widget-state";

export function TaskList({ data }) {
  const [widgetState, setWidgetState] = useWidgetState(() => ({
    selectedId: null,
  }));

  const selectTask = (id) => {
    setWidgetState((prev) => ({ ...prev, selectedId: id }));
  };

  return (
    <ul>
      {data.tasks.map((task) => (
        <li
          key={task.id}
          style={{
            fontWeight: widgetState?.selectedId === task.id ? "bold" : "normal",
          }}
          onClick={() => selectTask(task.id)}
        >
          {task.title}
        </li>
      ))}
    </ul>
  );
}
```

### Vanilla state example

```javascript
let tasks = [];
let widgetState = window.openai?.widgetState ?? { selectedId: null };

const updateFromToolResult = (toolResult) => {
  const nextTasks = toolResult?.structuredContent?.tasks;
  if (!nextTasks) return;
  tasks = nextTasks;
  renderTasks();
};

window.addEventListener(
  "message",
  (event) => {
    if (event.source !== window.parent) return;
    const message = event.data;
    if (!message || message.jsonrpc !== "2.0") return;
    if (message.method !== "ui/notifications/tool-result") return;
    updateFromToolResult(message.params);
  },
  { passive: true }
);

function selectTask(id) {
  widgetState = { ...widgetState, selectedId: id };
  window.openai?.setWidgetState?.(widgetState);
  renderTasks();
}

function renderTasks() {
  const list = document.querySelector("#task-list");
  list.innerHTML = tasks
    .map(
      (task) => `
        <li
          style="font-weight: ${widgetState.selectedId === task.id ? "bold" : "normal"}"
          onclick="selectTask('${task.id}')"
        >
          ${task.title}
        </li>
      `
    )
    .join("");
}

renderTasks();
```

### Structured state with `modelContent` / `privateContent`

`modelContent` exposes state to the model; `privateContent` stays UI-only.

```javascript
type StructuredWidgetState = {
  modelContent: string | Record<string, unknown> | null;
  privateContent: Record<string, unknown> | null;
  imageIds: string[];
};

const [state, setState] = useWidgetState<StructuredWidgetState>(null);

setState({
  modelContent: "Check out the latest updated image",
  privateContent: {
    currentView: "image-viewer",
    filters: ["crop", "sharpen"],
  },
  imageIds: ["file_123", "file_456"],
});
```

**Cross-session persistence:** integrate with your backend via OAuth-authenticated APIs; call tools from the UI with `tools/call` to store preferences/artifacts server-side.

## Building & bundling a component

Keep component code separate from server logic:

```
app/
  server/            # MCP server (Python or Node)
  web/               # Component bundle source
    package.json
    tsconfig.json
    src/component.tsx
    dist/component.js   # Build output
```

Initialize (Node 18+):

```bash
cd app/web
npm init -y
npm install react@^18 react-dom@^18
npm install -D typescript esbuild
```

### React entry — read tool results

```javascript
type ToolResult = { structuredContent?: unknown } | null;

export function useToolResult() {
  const [toolResult, setToolResult] = useState<ToolResult>(null);

  useEffect(() => {
    const onMessage = (event: MessageEvent) => {
      if (event.source !== window.parent) return;
      const message = event.data;
      if (!message || message.jsonrpc !== "2.0") return;
      if (message.method !== "ui/notifications/tool-result") return;
      setToolResult(message.params ?? null);
    };

    window.addEventListener("message", onMessage, { passive: true });
    return () => window.removeEventListener("message", onMessage);
  }, []);

  return toolResult;
}
```

### Bundle with esbuild

```json
{
  "scripts": {
    "build": "esbuild src/component.tsx --bundle --format=esm --outfile=dist/component.js"
  }
}
```

```bash
npm run build
```

This produces `dist/component.js`, which the MCP server inlines into the resource template (see `02-mcp-server.md`). Rebuild on component changes during development.

## Localization

The host mirrors locale to `document.documentElement.lang`.

```javascript
import { IntlProvider } from "react-intl";
import en from "./locales/en-US.json";
import es from "./locales/es-ES.json";

const messages: Record<string, Record<string, string>> = {
  "en-US": en,
  "es-ES": es,
};

export function App() {
  const locale = document.documentElement.lang || "en-US";
  return (
    <IntlProvider
      locale={locale}
      messages={messages[locale] ?? messages["en-US"]}
    >
      {/* Render UI with <FormattedMessage> or useIntl() */}
    </IntlProvider>
  );
}
```

## Host-backed navigation

Standard routing works; Skybridge mirrors iframe history to ChatGPT.

```javascript
export default function PizzaListRouter() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<PizzaListApp />}>
          <Route path="place/:placeId" element={<PizzaListApp />} />
        </Route>
      </Routes>
    </BrowserRouter>
  );
}
```

```javascript
const navigate = useNavigate();

function openDetails(placeId: string) {
  navigate(`place/${placeId}`, { replace: false });
}

function closeDetails() {
  navigate("..", { replace: true });
}
```

## Closing widgets & redirects (server-side metadata)

```json
{
  "role": "tool",
  "tool_call_id": "abc123",
  "content": "...",
  "metadata": {
    "_meta": {
      "ui": {
        "csp": {
          "connectDomains": ["https://api.myapp.example.com"],
          "resourceDomains": ["https://persistent.oaistatic.com"],
          "frameDomains": ["https://widgets.example.com"]
        }
      }
    },
    "openai/closeWidget": true,
    "openai/widgetCSP": {
      "redirect_domains": ["https://checkout.example.com"]
    },
    "openai/widgetDomain": "https://myapp.example.com"
  }
}
```

`frameDomains` allows iframe embeds (stricter review). `redirect_domains` enables external checkout flows with return links. The host includes `openai/widgetSessionId` in metadata to correlate logs and tool calls per widget instance.

## Display modes

- `inline` — rendered inline in the conversation (default).
- `pip` — picture-in-picture (may coerce to `fullscreen` on mobile).
- `fullscreen` — full-window.

Request a change with `requestDisplayMode({ mode })`; read the current mode from `window.openai.displayMode` or the `openai:set_globals` event.
