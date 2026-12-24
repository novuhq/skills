# Next.js Inbox Examples

The Inbox authenticates with a **signed subscriber token** from a route on your server. The client doesn't pass `subscriberId`. The token decides who the subscriber is. See [Security](./security.md) for the full flow.

## Token Route (Server)

```typescript
// app/api/novu-token/route.ts
import { Novu } from "@novu/api";
import { NextResponse } from "next/server";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });

export async function POST() {
  const user = await getCurrentUser(); // your auth (NextAuth, Clerk, Supabase, ...)
  if (!user) {
    return NextResponse.json({ error: "Not signed in" }, { status: 401 });
  }

  const { result } = await novu.subscribers.tokens.create({}, user.id);
  return NextResponse.json({ token: result.token });
}
```

If the Inbox passes `context` or the user subscribes to topics from the client, handle those bodies too. See [Security → Add the Token Route](./security.md#1-add-the-token-route-server).

## App Router Setup

The Inbox component is client-side only. Create a client component wrapper:

```tsx
// components/NotificationInbox.tsx
"use client";

import { Inbox } from "@novu/nextjs";

export function NotificationInbox() {
  return (
    <Inbox
      applicationIdentifier={process.env.NEXT_PUBLIC_NOVU_APP_ID!}
      tokenEndpoint="/api/novu-token"
    />
  );
}
```

Use it in a layout. Render it only for signed-in users, because the token route answers `401` otherwise:

```tsx
// app/layout.tsx
import { NotificationInbox } from "../components/NotificationInbox";

export default async function RootLayout({ children }) {
  const user = await getCurrentUser();

  return (
    <html>
      <body>
        <nav>{user && <NotificationInbox />}</nav>
        {children}
      </body>
    </html>
  );
}
```

## Pages Router Setup

```typescript
// pages/api/novu-token.ts
import type { NextApiRequest, NextApiResponse } from "next";
import { Novu } from "@novu/api";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY! });

export default async function handler(req: NextApiRequest, res: NextApiResponse) {
  if (req.method !== "POST") return res.status(405).end();

  const user = await getCurrentUser(req);
  if (!user) return res.status(401).json({ error: "Not signed in" });

  const { result } = await novu.subscribers.tokens.create({}, user.id);
  res.status(200).json({ token: result.token });
}
```

```tsx
// pages/_app.tsx
import { Inbox } from "@novu/nextjs";

function MyApp({ Component, pageProps }) {
  return (
    <>
      <nav>
        <Inbox
          applicationIdentifier={process.env.NEXT_PUBLIC_NOVU_APP_ID!}
          tokenEndpoint="/api/novu-token"
        />
      </nav>
      <Component {...pageProps} />
    </>
  );
}

export default MyApp;
```

## Environment Variables

```bash
# .env.local
NEXT_PUBLIC_NOVU_APP_ID=your-app-id        # Client-side (public)
NOVU_SECRET_KEY=your-secret-key             # Server-side only (token route)
```

**Important:** Use `NEXT_PUBLIC_` prefix for the app ID (client-safe). Never expose `NOVU_SECRET_KEY` to the client. Only the token route uses it.

## With Router Integration

Handle notification clicks with Next.js router:

```tsx
"use client";

import { Inbox } from "@novu/nextjs";
import { useRouter } from "next/navigation";

export function NotificationInbox() {
  const router = useRouter();

  return (
    <Inbox
      applicationIdentifier={process.env.NEXT_PUBLIC_NOVU_APP_ID!}
      tokenEndpoint="/api/novu-token"
      routerPush={(path) => router.push(path)}
      onNotificationClick={(notification) => {
        if (notification.redirect?.url) {
          router.push(notification.redirect.url);
        }
      }}
    />
  );
}
```

## Migrating from `subscriberHash`

`subscriberHash` (HMAC) is deprecated. Replace the server hash utility with the token route above, then:

```diff
 <Inbox
   applicationIdentifier={process.env.NEXT_PUBLIC_NOVU_APP_ID!}
-  subscriberId={user.id}
-  subscriberHash={subscriberHash}
+  tokenEndpoint="/api/novu-token"
 />
```

See [Security → Migrating from HMAC](./security.md#migrating-from-hmac) for enforcement and rollout.
