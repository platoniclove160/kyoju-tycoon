"use client";
import { useCallback, useEffect, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { configured, sb } from "@/lib/supabase";
import type { State } from "@/lib/types";
import { FxProvider, useFx } from "./fx";
import Start from "./Start";
import Game from "./Game";

export default function App() {
  return (
    <FxProvider>
      <Inner />
    </FxProvider>
  );
}

function Inner() {
  const { toast } = useFx();
  const [session, setSession] = useState<Session | null | undefined>(undefined);
  const [st, setSt] = useState<State | null>(null);

  useEffect(() => {
    if (!configured) return;
    const c = sb();
    c.auth.getSession().then(({ data }) => setSession(data.session));
    const { data } = c.auth.onAuthStateChange((_e, s) => {
      setSession(s);
      if (s && window.location.search.includes("code=")) window.history.replaceState(null, "", window.location.pathname);
    });
    return () => data.subscription.unsubscribe();
  }, []);

  const load = useCallback(async () => {
    const { data, error } = await sb().rpc("kt_state");
    if (error) { toast(error.message, true); return; }
    setSt(data as State);
  }, [toast]);

  useEffect(() => { if (session) load(); else setSt(null); }, [session, load]);

  if (!configured) return <Start mode="config" />;
  if (session === undefined) return <Start mode="loading" />;
  if (!session) return <Start mode="login" />;
  if (!st) return <Start mode="loading" />;
  if (!st.season) return <Start mode="wait" st={st} />;
  if (!st.me && st.season.status === "active") return <Start mode="setup" st={st} reload={load} />;
  return <Game st={st} reload={load} />;
}
