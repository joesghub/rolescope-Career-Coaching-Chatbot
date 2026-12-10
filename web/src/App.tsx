import { useState, useRef, useEffect } from "react";

// --- Public config -----------------------------------------------------------
// These two values are safe in the browser:
//   * SUPABASE_URL  — just the project address.
//   * ANON_KEY      — the public "anon" key. It only lets callers reach endpoints
//                     we've exposed, and Postgres RLS controls what data comes back.
// The OpenRouter key is deliberately NOT here. It lives server-side as an Edge
// Function secret, so it never ships in this browser bundle.
const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL as string;
const ANON_KEY = import.meta.env.VITE_SUPABASE_ANON_KEY as string;
const CHAT_URL = `${SUPABASE_URL}/functions/v1/chat`;

type Source = { title: string; onetsoc_code: string };
type Message = {
  role: "user" | "bot";
  text: string;
  sources?: Source[];
  error?: boolean;
};

// Quick-start questions so the demo is one click away.
const EXAMPLES = [
  "What does a registered nurse do?",
  "What skills does a software developer need?",
  "How much do nurses get paid?",
];

export default function App() {
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState("");
  const [loading, setLoading] = useState(false);
  const endRef = useRef<HTMLDivElement>(null);

  // Keep the newest message scrolled into view.
  useEffect(() => {
    endRef.current?.scrollIntoView({ behavior: "smooth" });
  }, [messages, loading]);

  async function ask(question: string) {
    const q = question.trim();
    if (!q || loading) return;

    if (!SUPABASE_URL || !ANON_KEY) {
      setMessages((m) => [
        ...m,
        {
          role: "bot",
          text: "Config missing: set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in web/.env.local, then restart the dev server.",
          error: true,
        },
      ]);
      return;
    }

    // Show the user's message immediately.
    setMessages((m) => [...m, { role: "user", text: q }]);
    setInput("");
    setLoading(true);

    try {
      // POST the question to our Edge Function (the "chat" endpoint).
      const res = await fetch(CHAT_URL, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          apikey: ANON_KEY,
          Authorization: `Bearer ${ANON_KEY}`,
        },
        body: JSON.stringify({ message: q }),
      });

      const data = await res.json();
      if (!res.ok) {
        throw new Error(data.error || `Request failed (${res.status})`);
      }

      // The function returns { answer, sources } — render both.
      setMessages((m) => [
        ...m,
        { role: "bot", text: data.answer, sources: data.sources ?? [] },
      ]);
    } catch (err) {
      setMessages((m) => [
        ...m,
        { role: "bot", text: `Something went wrong: ${String(err)}`, error: true },
      ]);
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="app">
      {messages.length > 0 && (
        <header className="header">
          <img className="logo" src="/rolescope-logo.png" alt="RoleScope" />
        </header>
      )}

      <main className="chat">
        {messages.length === 0 && (
          <div className="landing">
            <img className="landing-logo" src="/rolescope-logo.png" alt="RoleScope" />
            <h2>Career answers you can trust</h2>
            <p className="how">
              Ask about any occupation and RoleScope answers only from the U.S.
              Department of Labor's O*NET database, the official source. Ask what a
              role does day to day, the skills it takes, and how people prepare for
              it. Every answer cites the occupations it drew from, and when O*NET
              doesn't cover your question, RoleScope says so instead of guessing.
            </p>
            <div className="examples">
              <div className="ex-label">Try one</div>
              {EXAMPLES.map((ex) => (
                <button key={ex} onClick={() => ask(ex)} className="example">
                  {ex}
                </button>
              ))}
            </div>
          </div>
        )}

        {messages.map((m, i) => (
          <div key={i} className={`bubble ${m.role}${m.error ? " error" : ""}`}>
            <div className="text">{m.text}</div>

            {m.sources && m.sources.length > 0 && (
              <div className="sources">
                <span className="sources-label">Sources</span>
                {m.sources.map((s) => (
                  <span key={s.onetsoc_code} className="chip">
                    {s.title} <code>{s.onetsoc_code}</code>
                  </span>
                ))}
              </div>
            )}
          </div>
        ))}

        {loading && <div className="bubble bot loading">Searching O*NET…</div>}
        <div ref={endRef} />
      </main>

      <form
        className="composer"
        onSubmit={(e) => {
          e.preventDefault();
          ask(input);
        }}
      >
        <input
          type="text"
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="Ask about a career…"
          disabled={loading}
          autoFocus
        />
        <button type="submit" disabled={loading || !input.trim()}>
          Send
        </button>
      </form>
    </div>
  );
}
