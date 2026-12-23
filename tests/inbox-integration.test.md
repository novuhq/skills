# Inbox Integration Test

Tests understanding of Novu's in-app notification inbox component and client-side SDKs.

Pass threshold: 10/12

---

## Scenario 1

Which package should a React developer use for the Inbox component?

- A) `@novu/api`
- B) `@novu/react`
- C) `@novu/js`
- D) `@novu/framework`

**Correct: B**

`@novu/react` provides the React Inbox component, Bell, Notifications, and Preferences components.

---

## Scenario 2

Which package should a Next.js developer use?

- A) `@novu/react`
- B) `@novu/nextjs`
- C) `@novu/next`
- D) `@novu/framework/next`

**Correct: B**

`@novu/nextjs` is optimized for Next.js and handles SSR edge cases. `@novu/framework/next` is for serving workflows server-side, not the inbox.

---

## Scenario 3

How should a production app authenticate a subscriber for the Inbox?

- A) Compute `hmac-sha256(NOVU_SECRET_KEY, subscriberId)` on the server and pass it as `subscriberHash`
- B) Add a server route that calls `novu.subscribers.tokens.create({}, user.id)` and returns `{ token }`, then pass `tokenEndpoint="/api/novu-token"` to the Inbox
- C) Pass `NOVU_SECRET_KEY` to the Inbox so it can sign requests itself
- D) Pass only `subscriberId`, because the `applicationIdentifier` already authenticates the user

**Correct: B**

Signed subscriber tokens replace the deprecated HMAC `subscriberHash`. The server creates the token with `@novu/api` (`novu.subscribers.tokens.create(body, subscriberId)`) and returns `{ "token": "..." }`. The SDK calls the route with `POST` and renews the token before it expires (one hour by default). A is the legacy pattern, which stops working once **Require signed subscriber tokens** is on. C leaks the secret key. D allows impersonation.

---

## Scenario 4

Which identifier is safe to expose in client-side code?

- A) `NOVU_SECRET_KEY`
- B) `applicationIdentifier` (NOVU_APP_ID)
- C) Both are safe for client-side use
- D) Neither — all Novu identifiers must be server-side only

**Correct: B**

`applicationIdentifier` is a public identifier safe for client-side use. `NOVU_SECRET_KEY` must never be exposed to the client.

---

## Scenario 5

A developer integrates the Inbox but no notifications appear. Their workflow sends emails successfully. What's the most likely issue?

- A) The `applicationIdentifier` is wrong
- B) The workflow doesn't have a `step.inApp()` step
- C) The subscriber token is invalid
- D) WebSocket connection is blocked

**Correct: B**

The Inbox only shows notifications from workflows that include a `step.inApp()` step. Email-only workflows don't appear in the Inbox.

---

## Scenario 6

In a Next.js App Router project, what's required when using the Inbox component?

- A) Server-side rendering with `getServerSideProps`
- B) `"use client"` directive on the component
- C) Dynamic import with `next/dynamic`
- D) Wrapping in a `Suspense` boundary

**Correct: B**

The Inbox is a client-side component. In Next.js App Router, it must be in a file with the `"use client"` directive.

---

## Scenario 7

How does the Inbox receive real-time notification updates?

- A) Polling every 30 seconds
- B) Server-Sent Events (SSE)
- C) WebSocket connection (automatic, no setup needed)
- D) Manual refresh required

**Correct: C**

The Inbox component automatically establishes a WebSocket connection for real-time updates. No additional configuration is needed.

---

## Scenario 8

A developer wants to customize what happens when a notification's primary action button is clicked. How?

- A) Set `onClick` on the action in the workflow definition
- B) Use the `onPrimaryActionClick` prop on the Inbox component
- C) Add a `click` event listener to the Inbox DOM element
- D) Define the handler in the Novu dashboard

**Correct: B**

The Inbox component accepts `onPrimaryActionClick` and `onSecondaryActionClick` callback props.

---

## Scenario 9

A developer wants to build a completely custom notification UI (no pre-built components). Which package should they use?

- A) `@novu/react` with `renderNotification`
- B) `@novu/js` — headless client SDK
- C) `@novu/api` — REST API from the frontend
- D) Build from scratch with WebSocket API

**Correct: B**

`@novu/js` provides a headless client SDK with methods like `novu.notifications.list()`, `novu.notifications.read()`, etc. for building fully custom UIs.

---

## Scenario 10

How do you customize the visual appearance of the Inbox component?

- A) Override CSS classes directly
- B) Use the `appearance` prop with CSS variables
- C) Pass a `theme` prop with a Tailwind config
- D) Create a custom stylesheet and import it

**Correct: B**

The Inbox accepts an `appearance` prop with `variables` for colors, font size, border radius, and other visual properties.

---

## Scenario 11

A developer switches an Inbox to `tokenEndpoint="/api/novu-token"`. Which other props should they remove?

- A) None, keep `subscriberId` and `subscriberHash` as a fallback
- B) `subscriberId`, `subscriber`, `subscriberHash`, and `contextHash`
- C) Only `applicationIdentifier`, because the token replaces it
- D) Only `context`, because tokens can't carry context

**Correct: B**

The token decides who the subscriber is (and which context applies), so `subscriberId`, `subscriber`, `subscriberHash`, and `contextHash` must not be passed with a token, and TypeScript reports an error if they are. `applicationIdentifier` is still required. `context` stays, but with IDs only.

---

## Scenario 12

A multi-tenant app passes `context={{ tenant: org.id }}` to the Inbox and uses signed subscriber tokens. How is the tenant protected from tampering?

- A) Generate a `contextHash` of the canonicalized context and pass it to the Inbox
- B) The token route receives `{ "context": { "tenant": "..." } }`, checks the user belongs to that tenant (answering `403` otherwise), and signs the context into the token with `novu.subscribers.tokens.create({ context }, user.id)`
- C) Pass the full context with `data` from the client so Novu can validate it
- D) Context can't be protected, so use separate Novu environments per tenant

**Correct: B**

With tokens, the context is signed into the token on the server, and the browser can't change it. `contextHash` is deprecated. The route must never pass `body.context` to Novu as it is. Client context carries IDs only, and passing `data` from the client is a TypeScript error.
