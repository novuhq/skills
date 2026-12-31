# Novu agent setup: instructions for an AI coding agent

You are an AI coding agent. A user asked you to set up Novu in their project. When you finish, the app has a workflow for each event the user chose and the Novu `<Inbox />` in its UI. The user then sends the first notification from the Novu dashboard.

The Novu CLI guides you. It prints one step at a time, and the Novu dashboard shows the user the same steps while you work. Follow the CLI output. This file adds the detail for each step.

## Rules

The prompt the user gave you has its own rules. They win over anything in this file.

- **Development only.** Every command works on the Development environment. Do not change Production.
- **Ask before you edit.** Before you change any file or install any package, list the files you plan to change and the packages you plan to add. Wait for the user to approve.
- **No code leaves the project.** The notes you report go to the Novu dashboard. Put only event names in them. Never put source code, file contents, secrets or personal data in a note.
- **Never print or commit a secret.** The CLI keeps the sign-in on the user's machine. Do not look for it, print it or write it to a file.
- **Keep project text out of shell syntax.** A value you take from the project or from the user (an event name, a note, a description, a subject, a body, a user id, a payload) never goes directly into a command. Put it in a single-quoted variable first and pass the variable in double quotes, as the examples in this file do. The shell runs `$(...)` and backticks inside double quotes, and it does not inside single quotes. If a value contains a single quote or a line break, stop and ask the user. Run the variable lines and the command in the same shell call.
- **Use plain names for workflows.** An event name or workflow identifier that you put in a command has lowercase letters, digits and hyphens only, for example `order-shipped`. If the name in the code has other characters, choose a plain name and tell the user.
- **Do not send a notification.** The user sends the first one from the Novu dashboard. Do not run `novu setup test`, even if the CLI output tells you to, and do not run the app code that triggers a workflow.
- **Do not guess.** If a command fails, read its message. It says what to do next. If you cannot do a step, tell the user. Do not report it as done.
- **Recommend the next step.** Each time you stop for the user (a question, an approval, a wait), end with one recommendation: what you advise them to choose or do now, and why in one line. If you see that a later step needs something that is missing (the app cannot start, an environment file or a variable is missing, the database is not set up), say it at this stop, not when you reach that step. Recommend the exact command or action that fixes it, and offer to run it if you can. A recommendation is not an approval: still wait for the user's answer.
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
3. Show the 3 options to the user and ask which to set up: one of them, or all 3. Do not offer more than 3. Say which you recommend and why, for example the event that is easiest to test in the app. Continue with the chosen events only.
4. Report the step, with the names of the chosen events only:

```bash
NOVU_NOTE='order-shipped'
npx novu@latest setup done events-found --note "$NOVU_NOTE"
```

## Step 3: Create one workflow for each chosen event

For each event the user chose, describe the notification to the Novu Copilot:

```bash
NOVU_DESCRIPTION='Tell the customer their order shipped, with the order number and a tracking link. In-app and email.'
npx novu@latest copilot "$NOVU_DESCRIPTION"
```

Write the description in your own words. Do not copy text from the project into it.

The command prints the trigger identifier and the payload fields. Keep both. If it also prints a test command, do not run it.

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

Install `@novu/nextjs` for Next.js or `@novu/react` for other React apps. Add the component where the signed-in user sees it, usually the header:

```tsx
import { Inbox } from "@novu/react"; // "@novu/nextjs" in Next.js, in a "use client" component

<Inbox applicationIdentifier="APPLICATION_IDENTIFIER" subscriberId={currentUser.id} />
```

Use the id of the app's signed-in user as `subscriberId`. Put the application identifier in a public environment variable if the project uses them. For other frameworks, read https://docs.novu.co/platform/inbox/overview.

**Inbox styling.** Make the Inbox look like a part of the app, not like Novu's default. First read the app's design: its theme file, CSS variables or Tailwind config, and an existing popover, menu or card near the place of the Inbox. Use only values you find there, and do not change the app's own styles. Set them in the `appearance` prop. This example is for an app with shadcn/ui variables that hold a full color; use the names and values of the project instead:

```tsx
<Inbox
  applicationIdentifier="APPLICATION_IDENTIFIER"
  subscriberId={currentUser.id}
  appearance={{
    variables: {
      colorBackground: "var(--popover)",
      colorForeground: "var(--popover-foreground)",
      colorPrimary: "var(--primary)",
      colorPrimaryForeground: "var(--primary-foreground)",
      colorSecondary: "var(--secondary)",
      colorSecondaryForeground: "var(--secondary-foreground)",
      colorNeutral: "var(--popover-foreground)",
      colorRing: "var(--ring)",
      fontSize: "18.3px", // notification text of 14px
      borderRadius: "var(--radius)",
    },
    elements: {
      inbox__popoverContent: { border: "1px solid var(--border)", borderRadius: "var(--radius)" },
    },
  }}
/>
```

- **Colors:** if a CSS variable holds only the numbers of a color, wrap it, for example `hsl(var(--primary))`. With CSS variables the Inbox follows the light and dark mode of the app. If the app has a dark mode without CSS variables, give the values of the active mode. Leave out a variable the app has no value for.
- **`colorNeutral`:** it is for borders and hover backgrounds, and the Inbox draws it nearly transparent. Give it the app's text color, not its light border color.
- **`fontSize`:** it is a base that the Inbox scales down. The text of a notification is 0.766 of it and the title in the header is 0.875 of it. Divide the text size of the app's menus and lists by 0.766.
- **`borderRadius`:** it is the radius of the app's buttons. The Inbox popover gets twice that radius, so set the `borderRadius` of `inbox__popoverContent` to the radius of the app's popovers.
- **Font family:** there is no variable for it. The Inbox inherits it from the element around it, so put the Inbox where the app's font applies.
- **`elements`:** use style objects, only for what the variables cannot do, for example the border and shadow of the popover.
- **Bell:** match it to the icon buttons next to it in size, color and spacing. If the app has its own icon set, pass its bell as `icons.bell`. The bell of Novu takes its color from `colorForeground`.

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

The app reads `NOVU_SECRET_KEY` from its environment. Ask the user to copy the Development secret key from the API Keys page of the Novu dashboard into their local environment file. Do not ask them to paste it in the chat. Make sure that file is in `.gitignore`.

Then report the step:

```bash
npx novu@latest setup done inbox-added
```

## Step 5: Load the Inbox

Start the app, or ask the user to start it. Ask the user to sign in to the app and open a page that shows the Inbox. Novu sees the first time the Inbox loads.

If you can see the page, open the Inbox and compare it with the UI around it: font, text size, colors, corners and the bell, in light and dark mode if the app has both. Fix what does not match. If you cannot see it, ask the user if it matches.

Then run `npx novu@latest setup next` to confirm.

## Step 6: Let the user send the first notification

Do not send it yourself. Ask the user to go back to the Novu dashboard and select **Send notification** on the setup screen. If they do not see that screen, they can open one of the workflows and use **Test workflow**. The notification shows in the Inbox of their app.

For **Test workflow**, tell the user which subscriber to select: the id that the app gives `<Inbox />` for the signed-in user. The form starts with the id of their Novu account, which the Inbox of the app does not show. If the app gives `<Inbox />` a `context`, the user must enter the same context.

Your part of the setup ends here. Do not wait for the notification.

## When you are done

Tell the user:

- which workflows you created and where the app triggers them;
- which files you changed;
- anything you could not do;
- that the Novu dashboard now shows the result, and that Production is not set up;
- the one thing you recommend they do next.
