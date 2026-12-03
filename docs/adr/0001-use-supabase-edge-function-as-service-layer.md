# ADR-0001: Use a Supabase Edge Function as the service layer

## Date and status

2026-12-02 — Accepted

## Context

The chatbot must call an AI model through OpenRouter, and the OpenRouter API key
**must never appear in the browser or any client-side code**. That means we need a
server-side "service layer" that sits between the chat UI and both the model and the
O*NET data: it receives a question, retrieves the relevant O*NET records, builds a
grounded prompt, calls the model, and returns the answer.

We already use Supabase (Postgres + Auth) and host web apps on Vercel, so the choice is
about *where the server-side code lives*.

## Options

### 1. Supabase Edge Function (Deno)
- **Good:** Runs right next to the Postgres data we query, so retrieval is a local call.
  Secrets are set with `supabase secrets set` and never touch the client. It is the same
  "UI holds no secret, service layer does" pattern we will need for Plaid later, so we
  learn it once and reuse it.
- **Bad:** Deno runtime is less familiar than Node; a second deploy target alongside the
  Vercel UI.

### 2. Next.js API routes on Vercel
- **Good:** Very Vercel-native; one deploy for UI + server; familiar Node.
- **Bad:** Means adopting Next.js this week; the data still lives in Supabase, so we'd be
  reaching back to it from Vercel anyway. Does not build the Supabase-function muscle we
  want for Plaid.

### 3. Call the model directly from the browser
- **Good:** Simplest to wire up.
- **Bad:** **Disqualified** — it exposes the OpenRouter key in client code, which the
  assignment explicitly forbids and which is a real security hole.

## Decision

Use a **Supabase Edge Function** as the service layer. It keeps the OpenRouter key
server-side, sits next to the O*NET data for cheap retrieval, and teaches the exact
secret-holding service pattern we will reuse for the Plaid integration in the main app.

## Consequences

- **Easier:** Retrieval queries are local to Postgres; secret management is built in;
  the pattern transfers directly to future server-side work (Plaid).
- **Harder:** We work in the Deno runtime and manage a deploy separate from the Vercel
  UI. We must set and verify the `OPENROUTER_API_KEY` secret is server-side only.
- **Next steps:** Scaffold the function (Evening 3), set the secret, implement
  retrieve → prompt → OpenRouter → cited answer, and test with `curl` before the UI.
