# Novu agent setup: instructions for an AI coding agent

You are an AI coding agent. A user asked you to set up Novu in their project. When you finish, the app has a workflow for each event the user chose, the Novu `<Inbox />` in its UI, and one test notification visible in that Inbox.

The Novu CLI guides you. It prints one step at a time, and the Novu dashboard shows the user the same steps while you work. Follow the CLI output. This file adds the detail for each step.

## Rules

The prompt the user gave you has its own rules. They win over anything in this file.

- **Development only.** Every command works on the Development environment. Do not change Production.
- **Ask before you edit.** Before you change any file or install any package, list the files you plan to change and the packages you plan to add. Wait for the user to approve.
- **No code leaves the project.** The notes you report go to the Novu dashboard. Put only event names in them. Never put source code, file contents, secrets or personal data in a note.
- **Never print or commit a secret.** The CLI keeps the sign-in on the user's machine. Do not look for it, print it or write it to a file.
- **Keep project text out of shell syntax.** A value you take from the project or from the user (an event name, a note, a description, a subject, a body, a user id, a payload) never goes directly into a command. Put it in a single-quoted variable first and pass the variable in double quotes, as the examples in this file do. The shell runs `$(...)` and backticks inside double quotes, and it does not inside single quotes. If a value contains a single quote or a line break, stop and ask the user. Run the variable lines and the command in the same shell call.
- **Use plain names for workflows.** An event name or workflow identifier that you put in a command has lowercase letters, digits and hyphens only, for example `order-shipped`. If the name in the code has other characters, choose a plain name and tell the user.
- **Do not guess.** If a command fails, read its message. It says what to do next. If you cannot do a step, tell the user. Do not report it as done.
- **Stay in scope.** Do not open pull requests, set up providers, migrate templates or deploy.

## Step 1: Sign in

```bash
npx novu@latest init
```

The command prints an approval link and waits. Show the link to the user and ask them to approve it in the Novu dashboard. Do not stop the command while you wait. For the EU region, add `--region eu`.

After the approval, the command prints the current step. At any time, this command prints where the setup stands and what to do now:

```bash
npx novu@latest setup next
```

Run it again whenever you are not sure what comes next. If it prints all steps at one time, this Novu installation does not keep progress: do the steps in the order of this file and skip the `setup done` commands.

## Step 2: Choose the app events

1. Detect the framework from the project files (for example `next.config.*`, `vite.config.*`, `package.json` dependencies). Tell the user what you found.
2. Read the server code and find 3 events that should notify a user. Good examples: an order shipped, a payment failed, a comment on the user's item, an invitation. Prefer events that already exist in the code.
3. Show the 3 options to the user and ask which to set up: one of them, or all 3. Do not offer more than 3. Continue with the chosen events only.
4. Report the step, with the names of the chosen events only:

```bash
NOVU_NOTE='order-shipped'
npx novu@latest setup done events-found --note "$NOVU_NOTE"
```

## Step 3: Create one workflow for each chosen event

For each event the user chose, describe the notification to the Novu Copilot and give the event's name with `--event`:

```bash
NOVU_DESCRIPTION='Tell the customer their order shipped, with the order number and a tracking link. In-app and email.'
npx novu@latest copilot "$NOVU_DESCRIPTION" --event order-shipped
```

Write the description in your own words. Do not copy text from the project into it. The event name is the plain name you reported in step 2, so the workflow gets the name the user chose.

The command prints the trigger identifier, the payload fields and a test command. Keep all three. If it says the Copilot named the workflow differently, use the identifier it printed and tell the user.

If the command says the Copilot is not available, create the workflow from the default In-app + Email template:

```bash
NOVU_SUBJECT='Your order shipped'
NOVU_BODY='Order {{payload.orderId}} is on its way.'
npx novu@latest setup workflow order-shipped --subject "$NOVU_SUBJECT" --body "$NOVU_BODY"
```

Do not report this step. Novu sees the workflows by itself.

## Step 4: Add the Inbox and the triggers

Do this in parallel with step 3 if you can. First list the files you will change and wait for approval (see Rules).

**Inbox.** Read the application identifier:

```bash
npx novu@latest setup status
```

If the status lists a backend URL and a socket URL, the user's Novu is not the US cloud. Keep both for the code below. Without them the Inbox stays empty and the triggers go to the wrong place.

Install `@novu/nextjs` for Next.js or `@novu/react` for other React apps. Add the component where the signed-in user sees it, usually the header:

```tsx
import { Inbox } from "@novu/react"; // "@novu/nextjs" in Next.js, in a "use client" component

<Inbox applicationIdentifier="APPLICATION_IDENTIFIER" subscriberId={currentUser.id} />
```

Use the id of the app's signed-in user as `subscriberId`. Put the application identifier in a public environment variable if the project uses them.

Outside the US cloud, add the two URLs from the status:

```tsx
<Inbox
  applicationIdentifier="APPLICATION_IDENTIFIER"
  subscriberId={currentUser.id}
  backendUrl="BACKEND_URL"
  socketUrl="SOCKET_URL"
/>
```

For other frameworks, read https://docs.novu.co/platform/inbox/overview.

**Triggers.** Install `@novu/api`. In the server code, at the place where each chosen event happens, trigger its workflow with the trigger identifier and the payload fields from step 3:

```ts
import { Novu } from "@novu/api";

const novu = new Novu({ secretKey: process.env.NOVU_SECRET_KEY });

await novu.trigger({
  workflowId: "order-shipped",
  to: { subscriberId: user.id, email: user.email },
  payload: { orderId: order.id },
});
```

Outside the US cloud, give the client the backend URL too: `new Novu({ secretKey: process.env.NOVU_SECRET_KEY, serverURL: "BACKEND_URL" })`.

The app reads `NOVU_SECRET_KEY` from its environment. Ask the user to copy the Development secret key from the API Keys page of the Novu dashboard into their local environment file. Do not ask them to paste it in the chat. Make sure that file is in `.gitignore`.

Then report the step:

```bash
npx novu@latest setup done inbox-added
```

## Step 5: Load the Inbox

Start the app, or ask the user to start it. Ask the user to sign in to the app and open a page that shows the Inbox. Novu sees the first time the Inbox loads. Then run `npx novu@latest setup next` to confirm.

## Step 6: Send the first notification

Run the test command that step 3 printed for one workflow. Use the id of the user who is signed in to the app as the subscriber. Pass the id and the payload as variables:

```bash
NOVU_SUBSCRIBER_ID='USER_ID'
NOVU_PAYLOAD='{"orderId":"1234"}'
npx novu@latest setup test order-shipped --subscriber-id "$NOVU_SUBSCRIBER_ID" --payload "$NOVU_PAYLOAD"
```

If the Email step must send too, put the address in a variable the same way and add `--email "$NOVU_EMAIL"`. Ask the user to confirm that the notification shows in the Inbox. Then run `npx novu@latest setup next`. It prints that the setup is complete.

## When you are done

Tell the user:

- which workflows you created and where the app triggers them;
- which files you changed;
- anything you could not do;
- that the Novu dashboard now shows the result, and that Production is not set up.
