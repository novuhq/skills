# Multi-Tenancy with Contexts

Use **Contexts** to scope notifications by tenant, workspace, organization, environment, or feature area — without duplicating workflows or subscribers. The Inbox displays only notifications whose trigger context exactly matches the Inbox context.

> Contexts are a Novu primitive. If you're new to them, start with the [Contexts overview](https://docs.novu.co/platform/workflow/advanced-features/contexts).

## How context filtering works

The Inbox uses **exact-match** filtering. The full context object passed to the `<Inbox>` must equal (key for key, value for value) the context used at trigger time:

| Workflow Context | Inbox Context | Displayed? |
| --- | --- | --- |
| `{ tenant: "acme" }` | `{ tenant: "acme" }` | ✅ |
| `{}` | `{}` | ✅ |
| `{}` | `{ tenant: "acme" }` | ❌ |
| `{ tenant: "acme" }` | `{ tenant: "globex" }` | ❌ |
| `{ tenant: "acme" }` | `{}` | ❌ |
| `{ tenant: "acme", app: "first" }` | `{ tenant: "acme" }` | ❌ |

This isolation makes context predictable. It becomes tamper-resistant when the context is signed into the subscriber token on your server (see step 4).

## End-to-end setup

### 1. Define the tenant context

A tenant context is a JSON object that identifies a tenant. The `id` is the only required field; `data` is optional metadata.

```ts
const acmeContext = {
  tenant: {
    id: "acme-corp",
    data: {
      name: "Acme Corporation",
      plan: "enterprise",
      logo: "https://cdn.acme.com/logo.png",
    },
  },
};
```

You can also pass a bare string for simple cases:

```ts
const acmeContext = { tenant: "acme-corp" };
```

Contexts are **auto-created** when first seen by Novu (via a trigger or a subscriber token). When a token is created with context `data`, Novu replaces the stored data (no merge). Sending only the ID keeps the stored data.

To manage contexts manually, use the dashboard's **Contexts** section, the API, or `@novu/api`.

### 2. Trigger workflows with context

```typescript
import { Novu } from "@novu/api";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });

await novu.trigger({
  workflowId: "invoice-paid",
  to: { subscriberId: "user-123" },
  payload: { amount: "$250" },
  context: {
    tenant: {
      id: "acme-corp",
      data: { name: "Acme Corporation", plan: "enterprise" },
    },
  },
});
```

All notifications emitted by this trigger are isolated to the `acme-corp` tenant. They will only surface in an Inbox initialized with the same tenant context.

### 3. Filter the Inbox by tenant

```tsx
import { Inbox } from "@novu/react";

<Inbox
  applicationIdentifier="YOUR_NOVU_APP_ID"
  tokenEndpoint="/api/novu-token"
  context={{ tenant: "acme-corp" }}
/>;
```

The client passes context **IDs only**. Passing `data` in the client `context` is a TypeScript error. Set context data on the server (step 4).

If a subscriber switches tenants in your app, change the `context` prop. No remount is needed. The SDK asks your token route for a new token, refetches notifications, and moves the WebSocket to the new scope.

### 4. Sign the context into the token

Because `context` is set on the client, a hostile user could swap the tenant ID to peek at another tenant's notifications. To prevent that, your token route checks each context ID and signs the context into the subscriber token. The token decides the context, and the browser can't change it.

> This replaces the deprecated `contextHash` (an HMAC of the canonicalized context). Don't generate `contextHash` in new code.

The SDK sends `POST /api/novu-token` with `{ "context": { "tenant": "acme-corp" } }`:

```typescript
// app/api/novu-token/route.ts
import { Novu } from "@novu/api";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });
const forbidden = () => Response.json({ error: "forbidden" }, { status: 403 });

export async function POST(request: Request) {
  const user = await getCurrentUser();
  if (!user) return Response.json({ error: "Not signed in" }, { status: 401 });

  const body: { context?: Record<string, string> } = await request.json().catch(() => ({}));

  // Never pass body.context to Novu as it is. Check each ID and build the context yourself.
  const context: Record<string, string | { id: string; data?: object }> = {};
  for (const [type, id] of Object.entries(body.context ?? {})) {
    if (type !== "tenant") return forbidden();
    const organization = await findOrganization(user, id); // null if the user isn't a member
    if (!organization) return forbidden();
    context.tenant = {
      id: organization.id,
      data: { name: organization.name, plan: organization.plan },
    };
  }

  const { result } = await novu.subscribers.tokens.create({ context }, user.id);
  return Response.json({ token: result.token });
}
```

In `@novu/js`, switch tenants with `await novu.changeContext({ context: { tenant: "globex" } });`. In token mode `novu.context` returns `undefined`, so read `novu.contextKey` instead.

## Patterns

### Switching tenants client-side

```tsx
"use client";

import { useState } from "react";
import { Inbox } from "@novu/react";

export function MultiTenantInbox({ tenants }) {
  const [activeTenant, setActiveTenant] = useState(tenants[0]);

  return (
    <>
      <select
        value={activeTenant.id}
        onChange={(e) => setActiveTenant(tenants.find((t) => t.id === e.target.value))}
      >
        {tenants.map((t) => (
          <option key={t.id} value={t.id}>{t.data.name}</option>
        ))}
      </select>

      <Inbox
        applicationIdentifier={process.env.NEXT_PUBLIC_NOVU_APP_ID!}
        tokenEndpoint="/api/novu-token"
        context={{ tenant: activeTenant.id }}
      />
    </>
  );
}
```

Changing `context` makes the SDK request a new token with the new tenant ID. Your token route rejects (`403`) any tenant the user doesn't belong to, so there's nothing to precompute per tenant.

### Per-feature scoping

Contexts aren't limited to tenants — use them to scope by feature area, environment, or anything else:

```ts
context: {
  app: "billing",
  workspace: "production",
}
```

The Inbox in your billing dashboard sees only billing notifications; the inbox in your monitoring dashboard sees only monitoring notifications.

### Combining tenant + app

```ts
context: {
  tenant: { id: "acme-corp", data: { name: "Acme" } },
  app: "billing",
}
```

The Inbox must declare the same combined context to see these notifications.

## Using context data in templates

Once a context is created, its `data` is exposed in every template editor (email, in-app, SMS, push) via the `{{context}}` helper. This lets you personalize content per tenant from a single workflow definition.

Example In-App body:

```liquid
Hello {{subscriber.firstName}}, your {{context.tenant.data.plan}} plan
on {{context.tenant.data.name}} just renewed.
```

You can also branch workflow logic on context. See [Contexts in Workflows](https://docs.novu.co/platform/workflow/advanced-features/contexts/contexts-in-workflows).

## Operational notes

- **Auto-create**: contexts referenced for the first time are automatically created in Novu. Visible in the dashboard under **Contexts**.
- **Data on token creation**: creating a token with context `data` replaces the stored data. Tenant data is shared across users, so the last write wins. Send only the ID if you don't want to overwrite it.
- **Context + tokens**: the token decides the context. Validate every context ID in the token route and answer `403` for IDs the user can't access.
- **Deprecated `contextHash`**: HMAC context hashes still work until **Require signed subscriber tokens** is turned on for the environment. Migrate to tokens. See [Security](./security.md#migrating-from-hmac).
- **Tenant switch**: changing `context` fetches a new token, re-fetches notifications, and moves the WebSocket to the new scope.

## Common pitfalls

1. **Empty context vs no context** — `context={{}}` is treated as "no context". Notifications triggered with a non-empty context will not appear, and vice versa.
2. **Mismatched object shape** — `{ tenant: "acme" }` is not equal to `{ tenant: { id: "acme" } }`. Pick one shape and use it consistently in both trigger and Inbox.
3. **Passing `body.context` straight to `tokens.create`** — that lets the browser choose any tenant. Check each ID against the signed-in user and build the context on the server.
4. **Passing `data` in the client `context`** — it's a TypeScript error in token mode. Set context data in the token route.
5. **Storing secrets in `data`** — context data is read from the client. Don't include API keys, tokens, or PII you wouldn't otherwise expose.
