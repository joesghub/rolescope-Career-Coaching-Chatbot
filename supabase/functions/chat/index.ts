// RoleScope — chat Edge Function (the service layer / ADR-0001)
//
// Three jobs, in order:
//   1. RETRIEVE — run the full-text search (search_occupations) in Postgres
//   2. GROUND   — wrap the real O*NET rows in a prompt that forbids outside knowledge
//   3. CALL     — send that grounded prompt to the model via OpenRouter
//
// The OpenRouter key lives here as a secret and NEVER reaches the browser.

// Swap this one line to change models (any OpenRouter model id).
const MODEL = "openai/gpt-4o-mini";

// SUPABASE_URL and SUPABASE_ANON_KEY are injected automatically into every
// deployed function. OPENROUTER_API_KEY is the one secret you set yourself.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const OPENROUTER_API_KEY = Deno.env.get("OPENROUTER_API_KEY")!;

// Let the browser (your Vercel UI) call this function.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const { message } = await req.json();
    if (!message || typeof message !== "string") {
      return reply({ error: "Send JSON like { \"message\": \"...\" }" }, 400);
    }

    // 1. RETRIEVE — call the Postgres function through PostgREST.
    // (This is exactly what the supabase-js client does under the hood.)
    const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/search_occupations`, {
      method: "POST",
      headers: {
        "apikey": SUPABASE_ANON_KEY,
        "Authorization": `Bearer ${SUPABASE_ANON_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ q: message, max_results: 4 }),
    });
    if (!res.ok) throw new Error(`retrieval ${res.status}: ${await res.text()}`);
    const records = await res.json();

    // Closed-RAG gate: no matching records => refuse, and DON'T call the model.
    // This is what guarantees the bot never invents an answer.
    if (!Array.isArray(records) || records.length === 0) {
      return reply({
        answer:
          "I don't have information about that in the O*NET career data. " +
          "Try asking about a specific occupation — its tasks, skills, or the preparation it needs.",
        sources: [],
      });
    }

    // 2. GROUND — the model only ever sees these retrieved rows.
    const system = [
      "You are RoleScope, a career-coaching assistant.",
      "Answer ONLY using the O*NET records in the CONTEXT below.",
      "Do not use any outside knowledge. If the CONTEXT does not contain the answer,",
      "say you don't have that information rather than guessing.",
      "Always cite the occupation title(s) and O*NET-SOC code(s) you used.",
      "Be concise and practical.",
    ].join(" ");
    const userContent =
      `CONTEXT (O*NET records):\n${JSON.stringify(records, null, 2)}\n\nQUESTION: ${message}`;

    // 3. CALL — send the grounded prompt to OpenRouter.
    const or = await fetch("https://openrouter.ai/api/v1/chat/completions", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${OPENROUTER_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: MODEL,
        temperature: 0.2, // low = stick to the facts, don't get creative
        messages: [
          { role: "system", content: system },
          { role: "user", content: userContent },
        ],
      }),
    });
    if (!or.ok) throw new Error(`OpenRouter ${or.status}: ${await or.text()}`);
    const completion = await or.json();
    const answer = completion.choices?.[0]?.message?.content ?? "(no answer returned)";

    // Hand back the answer plus the occupations behind it (for citations in the UI).
    const sources = records.map((r: { title: string; onetsoc_code: string }) => ({
      title: r.title,
      onetsoc_code: r.onetsoc_code,
    }));
    return reply({ answer, sources });
  } catch (e) {
    return reply({ error: String(e) }, 500);
  }
});

function reply(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
