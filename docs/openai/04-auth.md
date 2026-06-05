# Authentication — No-Auth, OAuth 2.1 & Mixed Mode

> **Source:** https://developers.openai.com/apps-sdk/build/auth (Authenticate users)
> **Fetched:** 2026-06-05

The Apps SDK supports three authentication patterns for MCP apps in ChatGPT:

1. **No-auth (anonymous)** — read-only operations without user authentication.
2. **OAuth 2.1** — protected resources requiring token verification.
3. **Mixed mode** — optional auth; both public and authenticated access.

## OAuth 2.1 — participants

- **Resource server** — your MCP server, verifying access tokens on each request.
- **Authorization server** — the identity provider, issuing tokens and publishing metadata.
- **Client** — ChatGPT, supporting CIMD, DCR, and PKCE flows.

## Protected resource metadata

Expose at `GET https://your-mcp.example.com/.well-known/oauth-protected-resource`:

```json
{
  "resource": "https://your-mcp.example.com",
  "authorization_servers": ["https://auth.yourcompany.com"],
  "scopes_supported": ["files:read", "files:write"],
  "resource_documentation": "https://yourcompany.com/docs/mcp"
}
```

**Required:** `resource` (canonical HTTPS identifier; ChatGPT sends it as a query parameter), `authorization_servers` (issuer base URLs), `scopes_supported` (permission descriptions for consent UI). **Optional:** `resource_documentation`, `token_endpoint_auth_methods_supported`.

## Authorization server metadata

Publish at `https://auth.yourcompany.com/.well-known/oauth-authorization-server`:

```json
{
  "issuer": "https://auth.yourcompany.com",
  "authorization_endpoint": "https://auth.yourcompany.com/oauth2/v1/authorize",
  "token_endpoint": "https://auth.yourcompany.com/oauth2/v1/token",
  "client_id_metadata_document_supported": true,
  "token_endpoint_auth_methods_supported": ["none", "private_key_jwt"],
  "registration_endpoint": "https://auth.yourcompany.com/oauth2/v1/register",
  "code_challenge_methods_supported": ["S256"],
  "scopes_supported": ["files:read", "files:write"]
}
```

**Critical fields:**
- `authorization_endpoint`, `token_endpoint` — OAuth endpoints for authorization-code + PKCE.
- `client_id_metadata_document_supported: true` — enables CIMD for client registration.
- `token_endpoint_auth_methods_supported` — `none` (public clients), `private_key_jwt` (signed assertions).
- `registration_endpoint` — DCR support for dynamic client creation.

## Client registration methods

### CIMD (Client ID Metadata Documents) — preferred

ChatGPT uses an HTTPS metadata URL as its `client_id`; your authorization server fetches and validates the document. Token endpoint auth:
- `none` — public-client PKCE without a client secret.
- `private_key_jwt` — signed client assertions; ChatGPT publishes a CIMD with public JWKS at `/oauth/jwks.json`.

### DCR (Dynamic Client Registration) — alternative

Supports `registration_endpoint`. ChatGPT registers once per connector instance, then reuses the registered `client_id`.

## OAuth authorization flow

1. ChatGPT queries your MCP server for protected resource metadata.
2. ChatGPT identifies itself (CIMD URL as `client_id`, or DCR-generated client).
3. User invokes a tool; ChatGPT launches the authorization-code + PKCE flow.
4. User authenticates and consents to scopes.
5. ChatGPT exchanges the authorization code for an access token.
6. Token attaches to subsequent MCP requests: `Authorization: Bearer <token>`.
7. Server verifies the token (issuer, audience, expiration, scopes) before executing.

**Required query parameter:** ChatGPT appends `resource=https%3A%2F%2Fyour-mcp.example.com` to both authorization and token requests. Your authorization server must copy this into the access token's `aud` claim.

**Redirect URIs (allowlist both):**
- Production: `https://chatgpt.com/connector/oauth/{callback_id}`
- Legacy (still supported): `https://chatgpt.com/connector_platform_oauth_redirect`

## Per-tool auth with `securitySchemes`

Declare each tool's auth requirements. Multiple schemes (e.g. both `noauth` and `oauth2`) = optional auth (mixed mode).

```typescript
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";

declare const server: McpServer;

// Public + Optional Auth
server.registerTool(
  "search",
  {
    title: "Public Search",
    description: "Search public documents.",
    inputSchema: {
      q: z.string(),
    },
    outputSchema: {},
    securitySchemes: [
      { type: "noauth" },
      { type: "oauth2", scopes: ["search.read"] },
    ],
  },
  async ({ q }) => {
    return {
      content: [{ type: "text", text: `Results for ${q}` }],
      structuredContent: {},
    };
  }
);

// Auth Required
server.registerTool(
  "create_doc",
  {
    title: "Create Document",
    description: "Make a new doc in your account.",
    inputSchema: {
      title: z.string(),
    },
    outputSchema: {},
    securitySchemes: [{ type: "oauth2", scopes: ["docs.write"] }],
  },
  async ({ title }) => {
    return {
      content: [{ type: "text", text: `Created doc: ${title}` }],
      structuredContent: {},
    };
  }
);
```

**Scheme types:**
- `noauth` — callable anonymously; ChatGPT executes immediately.
- `oauth2` — requires an access token; include requested `scopes` for the consent UI.

## `WWW-Authenticate` challenge (triggers the login UI)

ChatGPT surfaces auth UI when **both** are true: (1) resource metadata is published at the well-known URL, and (2) the tool returns an error carrying `_meta["mcp/www_authenticate"]`. On token verification failure, return a 401-style result with the challenge:

```json
{
  "jsonrpc": "2.0",
  "id": 4,
  "result": {
    "content": [
      {
        "type": "text",
        "text": "Authentication required: no access token provided."
      }
    ],
    "_meta": {
      "mcp/www_authenticate": [
        "'Bearer resource_metadata=\"https://your-mcp.example.com/.well-known/oauth-protected-resource\", error=\"insufficient_scope\", error_description=\"You need to login to continue\"'"
      ]
    },
    "isError": true
  }
}
```

## Token verification (resource-server checks)

- Fetch signing keys from the authorization server (JWKS).
- Verify token signature and `iss` (issuer).
- Reject expired tokens (`exp` / `nbf`).
- Confirm `aud` matches your server and contains required scopes.
- Enforce app-specific policies.
- Return 401 with `WWW-Authenticate` on failure.

**SDK helpers:**
- Python MCP SDK: https://github.com/modelcontextprotocol/python-sdk?tab=readme-ov-file#authentication
- TypeScript MCP SDK: https://github.com/modelcontextprotocol/typescript-sdk?tab=readme-ov-file#proxy-authorization-requests-upstream

## Identity providers

- **Auth0** — MCP config guide: https://github.com/openai/openai-mcpkit/blob/main/python-authenticated-mcp-server-scaffold/README.md#2-configure-auth0-authentication
- **Stytch** — MCP server overview: https://stytch.com/docs/guides/connected-apps/mcp-server-overview

## Mutual TLS (mTLS)

ChatGPT presents OpenAI-managed client certificates. Validate by:
- Verifying the leaf certificate chains to the OpenAI Connectors mTLS CA.
- Confirming the certificate is valid for client authentication.
- Checking SAN `dnsName` is `mtls.prod.connectors.openai.com`.
- **Not** pinning the leaf certificate fingerprint (OpenAI rotates certificates).

**Certificates:**
- OpenAI Root CA: https://developers.openai.com/apps-sdk/mtls/openai-root-ca.pem
- OpenAI Connectors mTLS CA: https://developers.openai.com/apps-sdk/mtls/openai-connectors-mtls-ca.pem

## Testing & rollout

- **Local testing** — development tenant with short-lived tokens.
- **Dogfood** — gate access to trusted testers before broad rollout.
- **Rotation** — plan token revocation/refresh; treat missing/stale tokens as unauthenticated.
- **Debugging** — use MCP Inspector Auth settings to trace the OAuth flow: https://modelcontextprotocol.io/docs/tools/inspector
