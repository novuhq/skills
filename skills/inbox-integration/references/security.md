# Inbox Security: Signed Subscriber Tokens

The Inbox authenticates each user with a **signed subscriber token**. Your server creates the token with your `NOVU_SECRET_KEY`. The browser fetches it from a route you own and never sees the secret key.

> **HMAC is deprecated.** Subscriber tokens replace `subscriberHash`, `contextHash`, and `agentHash`. A hash never expires, carries no permissions, and can only be revoked by rotating your secret key. A token expires (one hour by default), the SDK renews it on its own, and it carries the subscriber's identity and context. Don't write new code that uses `subscriberHash`. See [Migrating from HMAC](#migrating-from-hmac) for existing apps.

Official docs: [Authenticate subscribers](https://docs.novu.co/platform/sdks/authenticate-subscribers) · [Migrate from HMAC](https://docs.novu.co/platform/sdks/authenticate-subscribers/migrate-from-hmac) · [Create a subscriber token (API)](https://docs.novu.co/api-reference/subscribers/create-a-subscriber-token)

## How It Works

1. The user signs in to **your** app as usual.
2. The Novu SDK sends `POST` to your token route (for example `/api/novu-token`) with cookies included.
3. Your route checks who is signed in and calls `novu.subscribers.tokens.create(body, subscriberId)`.
4. The route returns `{ "token": "<token>" }`. The SDK reads only `token`.
5. The SDK renews the token about 60 seconds before it expires, and moves the session and WebSocket to the new token.

The token decides who the subscriber is. **Don't pass `subscriberId`, `subscriber`, `subscriberHash`, or `contextHash` to the client SDK** when you use a token. TypeScript reports an error if you do.

Requires Novu SDKs **3.22.0 or later** (`@novu/api`, `@novu/react`, `@novu/nextjs`, `@novu/js`).

## 1. Add the Token Route (server)

The SDK sends one of three bodies:

| Body | When | What to do |
| --- | --- | --- |
| `{}` | Sign in | Create a token for the signed-in user |
| `{ "context": { ... } }` | The Inbox has a `context` prop | Check the user may access every context ID, then sign it into the token |
| `{ "topicKey": "..." }` | The user subscribes to a topic from the client | Check the user may subscribe, then create a topic grant |

Answer `401` when nobody is signed in (the SDK signs the user out) and `403` when the context or topic isn't allowed. A `5xx`, network error, or no answer within 10 seconds is treated as an outage.

### Next.js (App Router)

```typescript
// app/api/novu-token/route.ts
import { Novu } from "@novu/api";
import { NextResponse } from "next/server";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });

type TokenRequest = { context?: Record<string, string>; topicKey?: string };

const forbidden = () => NextResponse.json({ error: "forbidden" }, { status: 403 });

export async function POST(request: Request) {
  const user = await getCurrentUser(); // your auth
  if (!user) {
    return NextResponse.json({ error: "Not signed in" }, { status: 401 });
  }

  const body: TokenRequest = await request.json().catch(() => ({}));

  // Topic grant: only needed if subscribers join topics from the client.
  if (body.topicKey) {
    if (!(await canJoinTopic(user, body.topicKey))) return forbidden();
    const { result } = await novu.subscribers.tokens.create({ topic: body.topicKey }, user.id);
    return NextResponse.json({ token: result.token });
  }

  // Context: check every ID and build the context yourself.
  // Never pass body.context to Novu as it is.
  const context: Record<string, string | { id: string; data?: object }> = {};
  for (const [type, id] of Object.entries(body.context ?? {})) {
    if (type === "tenant") {
      const organization = await findOrganization(user, id); // null if not a member
      if (!organization) return forbidden();
      context.tenant = { id: organization.id, data: { plan: organization.plan } };
    } else {
      return forbidden(); // unknown context type
    }
  }

  const { result } = await novu.subscribers.tokens.create(
    { context },
    user.id, // always from your session, never from the request body
  );

  return NextResponse.json({ token: result.token });
}
```

### Express

```typescript
import express from "express";
import { Novu } from "@novu/api";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });
const app = express();

app.post("/api/novu-token", express.json(), async (req, res) => {
  const user = req.user; // your auth middleware
  if (!user) return res.status(401).json({ error: "unauthorized" });

  // Check each requested context ID and rebuild it (same rules as above).
  const context = await buildAllowedContext(user, req.body?.context); // null if any ID is not allowed
  if (context === null) return res.status(403).json({ error: "forbidden" });

  const { result } = await novu.subscribers.tokens.create({ context }, user.id);

  res.json({ token: result.token });
});
```

### Python

```python
import os
from novu_py import Novu

with Novu(secret_key=os.getenv("NOVU_SECRET_KEY", "")) as novu:
    res = novu.subscribers.tokens.create(
        subscriber_id=current_user.id,
        create_subscriber_token_request_dto={},
    )

    token = res.result.token
```

### Go

```go
import (
    "context"
    "os"

    novugo "github.com/novuhq/novu-go/v3"
    "github.com/novuhq/novu-go/v3/models/components"
)

s := novugo.New(novugo.WithSecurity(os.Getenv("NOVU_SECRET_KEY")))

res, err := s.Subscribers.Tokens.Create(
    context.Background(),
    currentUser.ID,
    components.CreateSubscriberTokenRequestDto{},
    nil,
)
token := res.CreateSubscriberTokenResponseDto.Token
```

### REST

```bash
curl -X POST "https://api.novu.co/v2/subscribers/user-123/tokens" \
  -H "Authorization: ApiKey $NOVU_SECRET_KEY" \
  -H "Content-Type: application/json" \
  -d '{ "context": { "tenant": "acme" } }'
```

EU region: `https://eu.api.novu.co`.

### `tokens.create` request body

All fields are optional. Unknown fields return `422`.

| Field | Type | Notes |
| --- | --- | --- |
| `context` | `Record<string, string \| { id: string; data?: object }>` | Up to 5 context types, each `data` ≤ 64 KB. Signed into the token |
| `subscriber` | `{ firstName, lastName, email, phone, avatar, locale, timezone, data }` | Profile fields |
| `scope` | `string[]` | Only value: `"channels:shared"` |
| `expiresIn` | `number` (seconds) | Login token: 1–3600, default 3600. Topic grant: 1–60, default 60 |
| `topic` | `string` | Makes this a topic grant. Can't be combined with `context`, `subscriber`, or `scope` |

Creating a token **doesn't create or read the subscriber**, so the subscriber doesn't need to exist yet. Create a new token on every call. Don't cache tokens.

## 2. Point the Client at the Route

### React / Next.js

```tsx
import { Inbox } from "@novu/react"; // or "@novu/nextjs"

<Inbox
  applicationIdentifier="YOUR_NOVU_APP_ID"
  tokenEndpoint="/api/novu-token"
/>
```

When several components share one session (Inbox, `<Preferences />`, hooks), put `tokenEndpoint` on `NovuProvider`:

```tsx
import { NovuProvider, Inbox } from "@novu/react";

<NovuProvider applicationIdentifier="YOUR_NOVU_APP_ID" tokenEndpoint="/api/novu-token">
  <Inbox />
</NovuProvider>
```

### `getToken` (custom fetch, bearer auth, React Native)

Use `getToken` instead of `tokenEndpoint` when you need your own headers. `tokenEndpoint` only sends cookies.

```tsx
import { Inbox, NovuProvider, type GetToken } from "@novu/react";

// `request` is the same body the route would receive: {}, { context }, or { topicKey }
const getToken: GetToken = async (request) => {
  const response = await fetch("https://api.example.com/novu-token", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${await getAccessToken()}`,
    },
    body: JSON.stringify(request),
  });
  if (response.status === 401 || response.status === 403) return null; // sign out
  if (!response.ok) throw new Error(`Token route answered ${response.status}`); // outage
  const { token } = await response.json();
  return token;
};

<NovuProvider applicationIdentifier="YOUR_NOVU_APP_ID" getToken={getToken}>
  <Inbox />
</NovuProvider>
```

Rules: return a new token on each call, return `null` to sign out, throw to signal an outage. `@novu/react-native` (React Native 0.74+) should use `getToken`, because `tokenEndpoint` must be an absolute URL there and only sends cookies.

### Vanilla JS (`@novu/js`)

```typescript
import { Novu } from "@novu/js";

const novu = new Novu({
  applicationIdentifier: "YOUR_NOVU_APP_ID",
  tokenEndpoint: "/api/novu-token",
});
```

With tokens, `novu.changeSubscriber()` rejects with a `NovuError`. Use `signIn()` / `signOut()` instead.

### Cross-origin token routes

If the token route is on another origin, the server must send `Access-Control-Allow-Origin` set to your app's exact origin (not `*`), `Access-Control-Allow-Credentials: true`, `Access-Control-Allow-Headers: Content-Type`, and answer `OPTIONS`.

## 3. Context Is Signed Into the Token

The client passes context **IDs only**, for example `context={{ tenant: org.id }}`. Your route checks each ID and signs it into the token, so the browser can't swap tenants. This replaces `contextHash`. Passing `data` in the client `context` is a TypeScript error. Set context data on the server instead:

```typescript
await novu.subscribers.tokens.create(
  { context: { tenant: { id: "acme", data: { name: "Acme Corp", plan: "enterprise" } } } },
  user.id,
);
```

Sending `data` replaces the stored context data (no merge). Sending only the ID keeps the stored data. See [Multi-Tenancy](./multi-tenancy.md).

## 4. Require Tokens in Production

Hashes and tokens work side by side until you turn enforcement on:

1. Test in **Development** first: **API Keys** → **Signed subscriber tokens** → turn on **Require signed subscriber tokens**.
2. In **Production**, watch the readiness card (**No logins yet** → **In progress** → **Almost ready** → **Ready**).
3. Turn on **Require signed subscriber tokens** for Production and confirm with **Turn on**. It applies within about a minute.

Once on, sessions without a token get `403 subscriber_token_required`, existing hash sessions get `401 subscriber_token_required`, and the legacy `/v1/widgets/*` routes are closed. **New Production environments require tokens from the start, and that can't be turned off.**

Self-hosted (3.22.0+): set `IS_SUBSCRIBER_TOKENS_ENABLED=true` on `api` and `ws`, and `VITE_IS_SUBSCRIBER_TOKENS_ENABLED=true` on `dashboard`, then `docker compose up -d`.

## Migrating from HMAC

1. Add the token route (above).
2. In the client, remove `subscriberId`, `subscriber`, `subscriberHash`, and `contextHash`, and add `tokenEndpoint="/api/novu-token"`. Keep `context`, but pass IDs only.
3. Remove `context` and `contextHash` from connect buttons, and `agentHash` from `useWebChat`. Set each private Web Chat agent's "Who can message the agent" to `rule`, because `agentHash` isn't checked with tokens.
4. Search the codebase for `subscriberHash`, `contextHash`, and `agentHash`.
5. Turn on enforcement in Development, then Production (above). Hash sessions last 15 days by default, and old mobile builds keep sending hashes until updated.
6. Remove the server-side hash code only once you're sure you won't roll back.

```diff
 <Inbox
   applicationIdentifier="YOUR_NOVU_APP_ID"
-  subscriberId={user.id}
-  subscriberHash={subscriberHash}
-  context={{ tenant: { id: org.id, data: { name: org.name } } }}
-  contextHash={contextHash}
+  tokenEndpoint="/api/novu-token"
+  context={{ tenant: org.id }}
 />
```

### Deprecated: HMAC reference

For reading legacy code only. `subscriberHash` was `HMAC-SHA256(key = NOVU_SECRET_KEY, message = subscriberId)` as hex, and `contextHash` was the same over the canonicalized context JSON. Replace both with a token route.

## Security Checklist

- **Never expose `NOVU_SECRET_KEY` on the client.** Only the token route uses it.
- **`applicationIdentifier` is public.** It's safe in client code.
- **Take the subscriber ID from your session**, never from the request body.
- **Check every context ID and topic key** in the token route before signing it. Answer `403` otherwise.
- **Answer `401` when the user isn't signed in.** The SDK signs them out.
- **Don't cache tokens.** Create a new one per request. The SDK handles renewal.
- **Turn on Require signed subscriber tokens in Production.**
