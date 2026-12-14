"use client";
import { createContext, useCallback, useContext, useEffect, useRef, useState } from "react";

type Float = { id: number; text: string; x: number; y: number; kind: string };
type Fx = {
  toast: (msg: string, err?: boolean) => void;
  float: (text: string, at?: { x: number; y: number } | null, kind?: "good" | "bad" | "money") => void;
};
const Ctx = createContext<Fx>({ toast: () => {}, float: () => {} });
export const useFx = () => useContext(Ctx);

export function FxProvider({ children }: { children: React.ReactNode }) {
  const [t, setT] = useState<{ msg: string; err: boolean; id: number } | null>(null);
  const [fl, setFl] = useState<Float[]>([]);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const seq = useRef(0);
  const toast = useCallback((msg: string, err = false) => {
    seq.current++;
    setT({ msg, err, id: seq.current });
    if (timer.current) clearTimeout(timer.current);
    timer.current = setTimeout(() => setT(null), err ? 3200 : 2400);
  }, []);
  const float = useCallback((text: string, at?: { x: number; y: number } | null, kind: string = "good") => {
    const id = ++seq.current;
    const x = at?.x ?? window.innerWidth / 2, y = at?.y ?? window.innerHeight / 2;
    setFl(f => [...f, { id, text, x, y, kind }]);
    setTimeout(() => setFl(f => f.filter(i => i.id !== id)), 1300);
  }, []);
  return (
    <Ctx.Provider value={{ toast, float }}>
      {children}
      {t && <div key={t.id} className={`toast ${t.err ? "err" : ""}`} role="status">{t.msg}</div>}
      {fl.map(f => <div key={f.id} className={`floaty ${f.kind === "bad" ? "bad" : f.kind === "money" ? "money" : ""}`} style={{ left: f.x, top: f.y - 10 }}>{f.text}</div>)}
    </Ctx.Provider>
  );
}

/** 값이 바뀌면 숫자가 굴러가며 바뀌고, 오르면 초록·내리면 빨강으로 번쩍인다 */
export function AN({ v, f = (n: number) => Math.round(n).toLocaleString("ko-KR"), good = "up" }: { v: number; f?: (n: number) => string; good?: "up" | "down" }) {
  const [shown, setShown] = useState(v);
  const [flash, setFlash] = useState("");
  const prev = useRef(v);
  useEffect(() => {
    const from = prev.current, to = v;
    prev.current = v;
    if (from === to) return;
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const better = (to > from) === (good === "up");
    setFlash(better ? "flash-up" : "flash-down");
    const ft = setTimeout(() => setFlash(""), 900);
    if (reduce) { setShown(to); return () => clearTimeout(ft); }
    let raf = 0;
    const t0 = performance.now();
    const step = (now: number) => {
      const p = Math.min(1, (now - t0) / 650);
      const e = 1 - Math.pow(1 - p, 3);
      setShown(from + (to - from) * e);
      if (p < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => { cancelAnimationFrame(raf); clearTimeout(ft); };
  }, [v, good]);
  return <span className={`num ${flash}`}>{f(shown)}</span>;
}

export function Coins({ n = 10 }: { n?: number }) {
  const [list] = useState(() => Array.from({ length: n }, () => ({
    x: Math.round((Math.random() - .5) * 320) + "px", y: Math.round(-60 - Math.random() * 120) + "px",
    r: Math.round(Math.random() * 540) + "deg", d: Math.random() * .3,
  })));
  return (
    <div className="coins" aria-hidden="true">
      {list.map((c, i) => <i key={i} style={{ ["--x" as string]: c.x, ["--y" as string]: c.y, ["--r" as string]: c.r, animationDelay: c.d + "s" } as React.CSSProperties} />)}
    </div>
  );
}

export function useNow(ms = 1000) {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => { const h = setInterval(() => setNow(Date.now()), ms); return () => clearInterval(h); }, [ms]);
  return now;
}
