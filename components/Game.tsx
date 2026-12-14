"use client";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { sb } from "@/lib/supabase";
import { AXN, BG, CH, D, ENDING, EV, FAC, FAM, SHOP, STAGE, W, num, susStage, won } from "@/lib/data";
import type { Cult, Me, State } from "@/lib/types";
import { AN, Coins, useFx, useNow } from "./fx";
import { DICON, Face, TICON } from "./Icons";

type Pos = { x: number; y: number } | null;
type Act = (key: string, fn: string, args?: Record<string, unknown>, e?: React.MouseEvent | null, ok?: (d: Record<string, unknown>) => void) => Promise<void>;
type Ctx = { st: State; me: Me; act: Act; busy: string | null; sel: number; setSel: (d: number) => void; open: (m: ModalT) => void; float: (t: string, p?: Pos, k?: "good" | "bad" | "money") => void };
type ModalT = null | { k: "ev"; id: number } | { k: "report" };

const pos = (e?: React.MouseEvent | null): Pos => (e ? { x: e.clientX, y: e.clientY } : null);
const TABS: [string, string][] = [["hq", "본부"], ["city", "신명시"], ["fol", "신도"], ["war", "전쟁"], ["news", "뉴스"]];
const NEWS_KEY = "kt_news_seen";

export default function Game({ st, reload }: { st: State; reload: () => Promise<void> }) {
  const { toast, float } = useFx();
  const [tab, setTab] = useState("hq");
  const [sel, setSel] = useState(2);
  const [modal, setModal] = useState<ModalT>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [newsSeen, setNewsSeen] = useState(0);
  const reportShown = useRef(false);
  const s = st.season!;
  const me = st.me;
  const now = useNow(1000);

  useEffect(() => { try { setNewsSeen(Number(localStorage.getItem(NEWS_KEY) || 0)); } catch { /* 저장소 없음 */ } }, []);
  useEffect(() => {
    if (tab !== "news" || !st.news[0]) return;
    setNewsSeen(st.news[0].id);
    try { localStorage.setItem(NEWS_KEY, String(st.news[0].id)); } catch { /* 저장소 없음 */ }
  }, [tab, st.news]);

  // 주기적으로 새로고침하고, 하루 마감 시각이 지나면 곧바로 다시 읽는다
  useEffect(() => { const h = setInterval(reload, 60000); return () => clearInterval(h); }, [reload]);
  const nextTick = new Date(s.next_tick_at).getTime();
  const fired = useRef(0);
  useEffect(() => {
    if (s.status === "active" && now > nextTick + 1500 && fired.current !== nextTick) { fired.current = nextTick; reload(); }
  }, [now, nextTick, s.status, reload]);

  // 접속하지 않는 동안 일어난 일
  useEffect(() => {
    if (me && me.unseen.some(l => l.kind !== "act") && !reportShown.current && !modal) { reportShown.current = true; setModal({ k: "report" }); }
  }, [me, modal]);

  const act: Act = useCallback(async (key, fn, args = {}, e, ok) => {
    setBusy(key);
    const { data, error } = await sb().rpc(fn, args);
    setBusy(null);
    if (error) { toast(error.message, true); if (e) float("✕", pos(e), "bad"); return; }
    const d = (data ?? {}) as Record<string, unknown>;
    if (ok) ok(d); else if (typeof d.msg === "string") toast(d.msg);
    await reload();
  }, [toast, float, reload]);

  const closeReport = async () => { setModal(null); await sb().rpc("kt_seen"); await reload(); };

  if (!me) return <Results st={st} />;

  const ctx: Ctx = { st, me, act, busy, sel, setSel, open: setModal, float };
  const ended = s.status === "ended" || me.status === "ended";
  const unreadNews = st.news.filter(n => n.id > newsSeen).length;
  const dots: Record<string, number> = { hq: me.events.length, news: Math.min(unreadNews, 99) };
  const left = Math.max(0, nextTick - now);
  const hh = Math.floor(left / 3600000), mm = Math.floor((left % 3600000) / 60000), ss = Math.floor((left % 60000) / 1000);
  const week = Math.min(4, Math.ceil(s.day / (s.total_days / 4)));

  return (
    <>
      <header className="top">
        <div className="in">
          <div className="brand">
            <Face />
            <div>
              <div className="bh">{me.name}</div>
              <small>{s.day}/{s.total_days}일차 · {STAGE[week - 1]}</small>
            </div>
          </div>
          <div className="chips">
            <div className="chip"><span>헌금</span><b><AN v={me.money} f={won} /></b></div>
            <div className="chip"><span>신도</span><b><AN v={me.total} /></b><small style={{ opacity: .85 }}> / {num(me.cap)}</small></div>
            <div className="chip"><span>영향력 · {me.rank}위</span><b><AN v={me.inf} /></b></div>
            <div className={`chip ${me.sus >= 60 ? "hot" : ""}`}><span>의심도</span><b><AN v={me.sus} good="down" /></b></div>
            <div className="chip"><span>행동력 {me.ap}</span><span className="ap">{Array.from({ length: 10 }, (_, i) => <i key={i} className={i < me.ap ? "on" : ""} />)}</span></div>
          </div>
          {s.status === "active" && (
            <div className="clock">다음 하루 마감<b>{left > 0 ? `${hh}:${String(mm).padStart(2, "0")}:${String(ss).padStart(2, "0")}` : "정산 중…"}</b></div>
          )}
        </div>
        {st.news.length > 0 && (
          <div className="ticker" aria-hidden="true">
            <div className="tr">{st.news.slice(0, 6).map(n => <span key={n.id}><b>{n.day}일차</b>{n.h}</span>)}</div>
          </div>
        )}
      </header>

      <div className="wrap">
        <nav className="tabs" aria-label="게임 메뉴">
          {TABS.map(([k, n]) => (
            <button key={k} aria-current={tab === k} onClick={() => { setTab(k); window.scrollTo({ top: 0 }); }}>
              {TICON[k]}{n}{dots[k] ? <span className="dot">{dots[k]}</span> : null}
            </button>
          ))}
        </nav>
        <main key={tab} className="view">
          {ended && tab === "hq" ? <Results st={st} /> : (
            <>
              {me.status === "arrested" && <div className="todo w" style={{ marginBottom: 16 }}><b>교주가 체포되었습니다</b><span>이번 시즌은 구경만 할 수 있습니다. 시즌이 끝나면 재산의 70%가 몰수된 채 정산됩니다.</span></div>}
              {tab === "hq" && <HQ {...ctx} />}
              {tab === "city" && <City {...ctx} />}
              {tab === "fol" && <Fol {...ctx} />}
              {tab === "war" && <War {...ctx} />}
              {tab === "news" && <NewsView st={st} />}
            </>
          )}
        </main>
      </div>

      {modal?.k === "ev" && <EventModal ctx={ctx} id={modal.id} close={() => setModal(null)} />}
      {modal?.k === "report" && <Report me={me} close={closeReport} />}
    </>
  );
}

/* ---------- 공용 ---------- */
function Modal({ children, close }: { children: React.ReactNode; close: () => void }) {
  useEffect(() => {
    const k = (e: KeyboardEvent) => { if (e.key === "Escape") close(); };
    window.addEventListener("keydown", k);
    return () => window.removeEventListener("keydown", k);
  }, [close]);
  return (
    <div className="modal" onClick={e => { if (e.target === e.currentTarget) close(); }}>
      <div className="mbox" role="dialog" aria-modal="true">{children}</div>
    </div>
  );
}

function B({ k, busy, className = "", children, ...p }: { k: string; busy: string | null } & React.ButtonHTMLAttributes<HTMLButtonElement>) {
  return <button className={`btn ${className} ${busy === k ? "busy" : ""}`} disabled={p.disabled || (busy !== null && busy !== k)} {...p}>{children}</button>;
}

function Gauge({ v }: { v: number }) {
  return (
    <>
      <div className={`gauge ${v >= 60 ? "hot" : v >= 30 ? "warn" : ""}`} key={v >= 60 ? "hot" : "ok"}>
        <i style={{ width: `${v}%` }} />
        {[30, 60, 85].map(t => <span key={t} className="tk" style={{ left: `${t}%` }} />)}
      </div>
      <div className="gscale"><span>조용함</span><span>주목 30</span><span>위험 60</span><span>붕괴 85</span><span>수사 100</span></div>
    </>
  );
}

const cultColor = (st: State, id: number | null) => (id === null ? "var(--line)" : id === st.me?.id ? "var(--pk)" : st.cults.find(c => c.id === id)?.color ?? "var(--line)");

/* ---------- 본부 ---------- */
function HQ({ st, me, act, busy, open }: Ctx) {
  const s = st.season!;
  const week4 = s.day > s.total_days - 7;
  const nx = FAC[me.fac + 1];
  const bgInfo = BG.find(b => b.id === me.bg);
  const crs: [string, string, string, boolean][] = [
    ["don1", "기부 쇼", "1,000만원 · 의심도 −12", me.money >= 1e7],
    ["don2", "통 큰 기부 쇼", "5,000만원 · 의심도 −30", me.money >= 5e7],
    ["lawyer", "변호사 선임", "500만원 · 탐사보도 2일 지연", me.pd > 0 && me.money >= 5e6],
    ["sue", "언론 소송", "1,000만원 · 3일간 의심도 동결, 지면 +15", me.sue_days === 0 && me.money >= 1e7],
    ["cut", "간부 꼬리 자르기", "간부 1명 잃음 · 의심도 −25", me.ncad > 0],
    ["conn", "인맥 동원", "인맥 3 · 의심도 −15", me.conn >= 3],
    ["hide", "교주 잠적", "3일 행동 불가 · 매일 의심도 −10", me.hide === 0],
  ];
  return (
    <>
      <div className="grid2 sec">
        <div className="pan">
          <h2>오늘의 할 일</h2>
          {me.inv > 0 && <div className="todo w"><b>수사 진행 중 — {me.inv}일 남음</b><span>의심도를 85 아래로 내리지 못하면 체포된다</span></div>}
          {me.pd > 0 && <div className="todo w"><b>탐사보도 방송까지 {me.pd}일</b><span>변호사로 늦추거나, 충성도 점검으로 PD를 찾아내라</span></div>}
          {me.hide > 0 && <div className="todo w"><b>교주 잠적 중 ({me.hide}일)</b><span>하루 마감마다 의심도 −10</span></div>}
          {me.protected && <div className="todo"><b>신규 교주 보호막</b><span>{me.joined_day + 2}일차까지 공격받지 않는다 (공격도 못 한다)</span></div>}
          {me.events.map(e => {
            const t = EV[e.kind];
            return (
              <button key={e.id} className={`todo ${t?.crisis ? "w" : ""}`} onClick={() => open({ k: "ev", id: e.id })}>
                <b>{t?.t ?? e.kind}</b><span>{t?.crisis ? "위기" : "신도 사연"} · 다음 하루 마감 전에 결정</span>
              </button>
            );
          })}
          {!me.events.length && !me.inv && !me.pd && <p className="mut">결정할 일이 없다. 신명시로 포교하러 가자.</p>}
          <button className="btn gh" style={{ marginTop: 8 }} onClick={() => open({ k: "report" })}>최근 소식 다시 보기</button>
        </div>
        <div className="pan">
          <div className="row between"><h2 style={{ margin: 0 }}>의심도</h2><span className={`tag ${me.sus >= 60 ? "red" : ""}`}>{susStage(me.sus)}</span></div>
          <p className={`big ${me.sus >= 60 ? "red" : ""}`} style={{ margin: "12px 0" }}><AN v={me.sus} good="down" /></p>
          <Gauge v={me.sus} />
          {me.sue_days > 0 && <p className="sm" style={{ marginTop: 8 }}><span className="tag gold">언론 소송 중 · {me.sue_days}일간 동결</span></p>}
          <div className="kv" style={{ marginTop: 14 }}>
            <div><span>평균 신앙도</span><b><AN v={me.faith} /></b></div>
            <div><span>인맥</span><b>{me.conn}/10</b></div>
            <div><span>시설</span><b style={{ fontSize: 16 }}>{FAC[me.fac].n}</b></div>
            <div><span>보안 등급</span><b>{me.sec}</b></div>
            <div><span>빚</span><b style={{ fontSize: 16 }}>{won(me.debt)}</b></div>
            {(week4 || me.offshore > 0) && <div><span>해외 계좌</span><b style={{ fontSize: 16 }}><AN v={me.offshore} f={won} /></b></div>}
          </div>
        </div>
      </div>

      <section className="sec">
        <div className="sec-h"><h2>위기 대응</h2><span className="sm mut">의심도는 저절로 내려가지 않는다. 헌금을 써야 한다.</span></div>
        <div className="chs">
          {crs.map(([k, n, d, ok]) => <B key={k} k={"cr" + k} busy={busy} className="gh" disabled={!ok} onClick={e => act("cr" + k, "kt_crisis", { p_kind: k }, e)}>{n}<small>{d}</small></B>)}
        </div>
      </section>

      {week4 && (
        <section className="sec pan" style={{ borderColor: "var(--rd)" }}>
          <h2>심판기 — 도피 자금</h2>
          <p className="sm">마지막 날 밤 신명시 합동 수사가 열린다. 의심도 50을 넘으면 1점당 체포 확률 +2%. 체포되면 재산의 70%가 몰수된다. 해외 계좌에 1억원 이상 옮기고 도피를 예약하면, 남은 헌금과 신도를 버리고 해외로 뜬다.</p>
          <div className="row">
            <B k="off1" busy={busy} onClick={e => act("off1", "kt_offshore", { p_amount: 1e7 }, e)}>1,000만원 이체</B>
            <B k="off5" busy={busy} onClick={e => act("off5", "kt_offshore", { p_amount: 5e7 }, e)}>5,000만원 이체</B>
            <B k="offa" busy={busy} className="pk" onClick={e => act("offa", "kt_offshore", { p_amount: -1 }, e)}>전액 이체</B>
            <B k="flee" busy={busy} className={me.flee ? "gd" : "gh"} onClick={e => act("flee", "kt_flee", { p_on: !me.flee }, e)}>{me.flee ? "도피 예약됨 (취소)" : "해외 도피 예약"}</B>
          </div>
        </section>
      )}

      <section className="sec">
        <h2>시설 확장</h2>
        <div className="pan row between">
          <div>
            <b>{FAC[me.fac].n}</b> <span className="mut sm">수용 {num(me.cap)}명 · 헌금 +{me.fac * 10}% · 간부 자리 {me.fac + 2}</span>
            {nx && <p className="sm" style={{ margin: "4px 0 0" }}>다음: <b>{nx.n}</b> 수용 {num(nx.cap)}명 · 의심도 +5</p>}
          </div>
          {nx && me.fac_cost !== null
            ? <B k="fac" busy={busy} className="pk" disabled={me.money < me.fac_cost} onClick={e => act("fac", "kt_facility", {}, e)}>{won(me.fac_cost)}로 짓기</B>
            : <span className="tag gold">최고 단계</span>}
        </div>
        <div className="bar" style={{ marginTop: 10, height: 12 }}><i style={{ width: `${Math.min(100, me.total / me.cap * 100)}%`, background: me.total >= me.cap ? "var(--rd)" : "var(--pk)" }} /></div>
        <p className="xs mut" style={{ marginTop: 4 }}>수용 인원 {num(me.total)} / {num(me.cap)}{me.total >= me.cap ? " — 꽉 차서 더 받을 수 없다" : ""}</p>
      </section>

      <section className="sec">
        <div className="sec-h"><h2>돈벌이</h2><span className="sm mut">수익은 하루 마감마다 들어온다</span></div>
        <div className="grid">
          {SHOP.map(it => (
            <div key={it.id} className="card">
              <div className="hd"><b>{it.n}</b><span className={`tag ${it.k === "굿즈" ? "gold" : ""}`}>{it.k}</span></div>
              <span className="sm mut">{it.d}</span>
              <span className="sm">{it.flat ? `하루 ${won(it.flat)}` : `신도 1명당 하루 ${won(it.per!)}`} · 의심도 하루 +{it.sus}{it.tax ? " · 세무조사 위험" : ""}</span>
              {me.shop[it.id] ? <span className="tag green">{me.shop[it.id]}일차부터 운영 중</span>
                : <B k={"buy" + it.id} busy={busy} disabled={me.money < it.cost} onClick={e => act("buy" + it.id, "kt_buy", { p_item: it.id }, e, () => {})}>개시 {won(it.cost)}</B>}
            </div>
          ))}
        </div>
      </section>

      <section className="sec">
        <h2>교리</h2>
        <div className="pan">
          <b style={{ fontSize: 18 }}>{me.w.map((i, si) => W[si][i].t).join(" + ")}</b>
          <div className="ax" style={{ marginTop: 6 }}>{["m", "f", "h"].map(a => <i key={a}>{AXN[a]} {me.ax[a]}</i>)}</div>
          <p className="sm mut" style={{ margin: "8px 0 0" }}>출신: {bgInfo?.n} — {bgInfo?.p}</p>
        </div>
      </section>
    </>
  );
}

/* ---------- 신명시 ---------- */
function City({ st, me, act, busy, sel, setSel, float }: Ctx) {
  const d = D[sel];
  const dist = st.districts[sel];
  const rem = Math.max(0, d.pop - (dist?.used ?? 0));
  const others = st.cults.filter(c => c.id !== me.id && c.status === "active");
  return (
    <div className="grid2">
      <div>
        <div className="map">
          {D.map((x, i) => {
            const rep = st.districts[i]?.rep ?? null;
            const rc = cultColor(st, rep);
            const repName = rep === null ? "대표 없음" : rep === me.id ? "대표: 우리 교단" : "대표: " + (st.cults.find(c => c.id === rep)?.name ?? "");
            return (
              <button key={x.id} className="tile" style={{ borderTopColor: rc }} aria-pressed={sel === i} onClick={() => setSel(i)}>
                {DICON[i]}
                <b>{x.n}</b>
                <span className="mine">내 신도 {num(me.fol[i])}</span>
                <span className="bar">
                  <i style={{ width: `${me.fol[i] / x.pop * 100}%`, background: "var(--pk)" }} />
                  {others.map(c => <i key={c.id} style={{ width: `${c.fol[i] / x.pop * 100}%`, background: c.color }} />)}
                </span>
                <span className="hide-s">{repName}</span>
              </button>
            );
          })}
        </div>
        <div className="legend">
          <span><i style={{ background: "var(--pk)" }} />{me.name} (나)</span>
          {others.slice(0, 12).map(c => <span key={c.id}><i style={{ background: c.color }} />{c.name}</span>)}
        </div>
        <p className="sm mut" style={{ marginTop: 8 }}>타일 윗줄 색은 구역 대표 교단. 하루 마감마다 정산되고, 대표 교단은 그 구역 포교·헌금 +20%를 받지만 의심도가 더 오른다.</p>
      </div>
      <div className="pan">
        <div className="row between"><h2 style={{ margin: 0 }}>{d.n}</h2><span className="tag">{AXN[d.ax]} 교리가 잘 먹힘</span></div>
        <p className="sm" style={{ marginTop: 6 }}>{d.who} · {d.tip}</p>
        <div className="kv" style={{ margin: "12px 0" }}>
          <div><span>주민</span><b>{num(d.pop)}</b></div>
          <div><span>남은 포교 대상</span><b><AN v={rem} /></b></div>
          <div><span>1명당 하루 헌금</span><b style={{ fontSize: 16 }}>{won(d.don)}</b></div>
          <div><span>의심도 배율</span><b>×{d.sus}</b></div>
        </div>
        {me.protest[sel] > 0 && <p className="red sm"><b>피해자 가족모임 시위 중 ({me.protest[sel]}일)</b> — 포교 효율 −50%</p>}
        <h3>포교 지시 <span className="sm mut">(행동력 1)</span></h3>
        <div className="chs">
          {CH.map(c => {
            const mult = d.ch[c.id];
            const k = "rec" + c.id;
            return (
              <B key={c.id} k={k} busy={busy} disabled={me.money < c.cost || me.ap < 1 || me.hide > 0 || me.status !== "active"}
                onClick={e => { const p = pos(e); act(k, "kt_recruit", { p_d: sel, p_ch: c.id }, e, r => {
                  const g = Number(r.gain ?? 0);
                  float(g > 0 ? `+${g}명` : "+0", p, g > 0 ? "good" : "bad");
                  if (r.note) float(String(r.note), p && { x: p.x, y: p.y - 40 }, r.note === "바이럴 대박!" ? "money" : "bad");
                }); }}>
                <b>{c.n}</b>{mult ? <> <span className={`tag ${mult >= 1 ? "" : "red"}`}>{mult >= 1 ? "×" + mult : "비추천"}</span></> : null}
                <small>{c.cost ? won(c.cost) : "무료"} · 의심도 +{(c.sus * d.sus).toFixed(1)} · {c.d}</small>
              </B>
            );
          })}
        </div>
      </div>
    </div>
  );
}

/* ---------- 신도 ---------- */
function Fol({ me, act, busy, float }: Ctx) {
  const lock = me.ap < 1 || me.hide > 0 || me.status !== "active";
  return (
    <>
      <section className="sec">
        <h2>예배와 집회</h2>
        <p className="sm mut">평균 신앙도 <b><AN v={me.faith} /></b>. 매일 저절로 떨어지고, 30 밑이면 신도가 무더기로 떠난다. 신앙도가 낮으면 라이벌에게 빼앗기기도 쉽다.</p>
        <div className="bar" style={{ height: 14, margin: "8px 0 14px" }}><i style={{ width: `${me.faith}%`, background: me.faith < 30 ? "var(--rd)" : "var(--pk)" }} /></div>
        <div className="chs">
          <B k="ws" busy={busy} disabled={lock} onClick={e => { const p = pos(e); act("ws", "kt_worship", { p_kind: "s" }, e, () => float("신앙도 ↑", p)); }}>교리 강의<small>무료 · 신앙도 +{me.bg === "aca" ? 8 : 6}</small></B>
          <B k="wr" busy={busy} disabled={lock || me.money < 3e6} onClick={e => { const p = pos(e); act("wr", "kt_worship", { p_kind: "r" }, e, () => float("신앙도 +13", p)); }}>부흥 집회<small>300만원 · 신앙도 +13</small></B>
          <B k="wm" busy={busy} className="gd" disabled={lock || me.money < 1e6} onClick={e => { const p = pos(e); act("wm", "kt_worship", { p_kind: "m" }, e, r => { float(r.ok ? "기적!" : "줄 끊어짐…", p, r.ok ? "money" : "bad"); }); }}>
            기적 쇼<small>100만원 · 성공 {Math.round((0.5 + 0.07 * me.ax.m + (me.bg === "mag" ? 0.2 : 0)) * 100)}% · 실패 시 망신</small></B>
          <B k="chk" busy={busy} className="gh" disabled={lock} onClick={e => act("chk", "kt_check", {}, e)}>간부 충성도 점검<small>간부 신앙도 +12 · 스파이·PD 색출</small></B>
        </div>
      </section>
      <section className="sec">
        <div className="sec-h"><h2>간부와 열성 신도</h2><span className="sm mut">간부 {me.ncad}/{me.fac + 2} · 간부 1명당 헌금·포교 +4%</span></div>
        <p className="sm mut">나머지 {num(Math.max(0, me.total - me.cards.length))}명은 숫자로만 남는다. 신도가 늘면 열성 신도 카드가 생긴다.</p>
        <div className="grid">
          {me.cards.map(c => {
            const fam = FAM[c.give > 3e7 ? 3 : c.give > 1e7 ? 2 : c.give > 3e6 ? 1 : 0];
            return (
              <div key={c.id} className="card">
                <div className="hd"><div><b>{c.name}</b> <span className="sm mut">{c.age}세 · {c.job}</span></div><span className={`tag ${c.rank === "간부" ? "" : "gold"}`}>{c.rank}</span></div>
                <span className="sm">{c.story}.</span>
                <div className="bar"><i style={{ width: `${c.faith}%`, background: c.faith < 35 ? "var(--rd)" : "var(--ink)" }} /></div>
                <span className="sm mut">신앙도 {c.faith}{c.faith < 35 && c.rank === "간부" ? " — 내부 고발 위험" : ""}</span>
                <div className="loss">누적 헌금 <b>{won(c.give)}</b> · {c.joined_day}일차부터<br />{fam}</div>
                {c.rank === "열성" && <B k={"pr" + c.id} busy={busy} className="gh" disabled={c.faith < 60 || me.status !== "active"} onClick={e => act("pr" + c.id, "kt_promote", { p_id: c.id }, e)}>간부로 임명{c.faith < 60 ? " (신앙도 60 필요)" : ""}</B>}
              </div>
            );
          })}
          {!me.cards.length && <p className="mut">아직 열성 신도가 없다. 신도가 90명을 넘으면 첫 카드가 생긴다.</p>}
        </div>
      </section>
    </>
  );
}

/* ---------- 전쟁 ---------- */
function War({ st, me, act, busy }: Ctx) {
  const rivals = st.cults.filter(c => c.id !== me.id);
  const blocked = me.protected || me.attacks_today >= 3 || me.ap < 1 || me.hide > 0 || me.status !== "active";
  return (
    <>
      <section className="sec pan">
        <div className="row between"><h2 style={{ margin: 0 }}>칼보다 펜</h2><span className="tag">오늘 공격 {me.attacks_today}/3</span></div>
        <p className="sm" style={{ marginTop: 8 }}>
          {me.protected ? <><b>신규 교주 보호막</b> — {me.joined_day + 2}일차까지는 공격받지 않는 대신 공격도 못 한다. </> : "같은 상대는 하루 1회. "}
          위장 신도를 잠입시키면 하루 마감마다 비리 자료를 모은다. 자료를 언론사에 넘기면 의심도, 국세청은 헌금, 맘카페는 포교에 피해를 준다.
        </p>
        <div className="row sm">
          <span>보안 등급 <b>{me.sec}</b> (시설 {me.fac} + 투자 {me.sec_up})</span>
          <B k="sec" busy={busy} className="gh" disabled={me.sec_up >= 3 || me.money < 1e7} onClick={e => act("sec", "kt_secup", {}, e)}>보안 투자 1,000만원</B>
          {me.shield && <span className="tag gold">이중 스파이 대기 중</span>}
        </div>
      </section>
      <div className="grid2">
        {rivals.map(r => <Rival key={r.id} r={r} me={me} act={act} busy={busy} blocked={blocked} />)}
      </div>
      <section className="sec" style={{ marginTop: 24 }}>
        <h3>공격·피격 기록</h3>
        {me.log.length ? <ul className="sm" style={{ paddingLeft: 18 }}>{me.log.map(l => <li key={l.id}><span className="mut">{l.day}일차</span> {l.kind === "hit" ? "🛡 " : ""}{l.text}</li>)}</ul> : <p className="sm mut">아직 기록이 없다.</p>}
        <p className="xs mut">개종 공작·공개 교리 토론·주말 대형 집회는 다음 업데이트에서 열린다.</p>
      </section>
    </>
  );
}

function Rival({ r, me, act, busy, blocked }: { r: Cult; me: Me; act: Act; busy: string | null; blocked: boolean }) {
  const hit = me.hit_today.includes(r.id);
  const dis = blocked || hit || r.status !== "active" || r.protected;
  const ev = me.evidence.filter(e => e.target === r.id);
  const spy = me.spies.includes(r.id);
  const weak = r.inf * 3 < me.inf;
  return (
    <div className="pan rv" style={{ borderLeftColor: r.color }}>
      <div className="row between"><h3 style={{ margin: 0 }}>{r.name}</h3><span className="sm mut">{r.leader} · {AXN[r.ax] ?? ""}{r.npc ? " · NPC" : ""}</span></div>
      {r.status !== "active" ? <p className="red" style={{ marginTop: 8 }}><b>{r.status === "arrested" ? "무너짐 — 교주 체포" : "시즌 종료"}</b></p> : (
        <>
          <div className="kv" style={{ margin: "10px 0" }}>
            <div><span>신도</span><b>{num(r.total)}</b></div>
            <div><span>영향력</span><b>{num(r.inf)}</b></div>
            <div><span>의심도</span><b className={r.sus >= 60 ? "red" : ""}>{r.sus}</b></div>
            <div><span>신앙도·보안</span><b>{r.faith} · {r.sec}</b></div>
          </div>
          {r.protected && <p className="sm"><span className="tag ink">보호막 중</span></p>}
          {weak && <p className="sm mut">약한 상대 — 공격으로 얻는 것이 크게 준다</p>}
          {hit && <p className="sm mut">오늘은 이미 공격했다</p>}
          <B k={"spy" + r.id} busy={busy} disabled={dis || spy || me.money < 3e6} onClick={e => act("spy" + r.id, "kt_spy", { p_target: r.id }, e)}>
            {spy ? "위장 신도 잠입 중" : "위장 신도 잠입"}<small>300만원 · 성공 {Math.round(Math.max(.25, Math.min(.85, .85 - .1 * r.sec)) * 100)}%</small>
          </B>
          {ev.length > 0 && (
            <div style={{ marginTop: 12 }}>
              <h3>확보한 비리 자료</h3>
              {ev.map(e => (
                <div key={e.id} className="row" style={{ marginBottom: 8 }}>
                  <span className="tag gold">{e.type}</span>
                  {([["press", "언론사"], ["tax", "국세청"], ["mom", "맘카페"]] as const).map(([o, n]) => (
                    <B key={o} k={`lk${e.id}${o}`} busy={busy} className="gh" style={{ minHeight: 40, padding: "6px 12px" }} disabled={dis}
                      onClick={ev2 => act(`lk${e.id}${o}`, "kt_leak", { p_evidence: e.id, p_outlet: o }, ev2)}>{n}</B>
                  ))}
                </div>
              ))}
            </div>
          )}
        </>
      )}
    </div>
  );
}

/* ---------- 뉴스 ---------- */
function NewsView({ st }: { st: State }) {
  return (
    <div className="grid2">
      <div>
        <h2>신명일보</h2>
        {st.news.map(n => (
          <article key={n.id} className="news">
            <span className="xs mut" style={{ fontFamily: "Noto Sans KR" }}>{n.day}일차</span>
            <h4>{n.h}</h4>
            <div className="c">{n.c.map((c, i) => <p key={i}>💬 {c}</p>)}</div>
            {n.v && <div className="v">피해 신도: “{n.v}”</div>}
          </article>
        ))}
      </div>
      <div className="stack">
        <Ranking st={st} />
        <Hof st={st} />
      </div>
    </div>
  );
}

function Ranking({ st }: { st: State }) {
  return (
    <div className="pan">
      <h2>시즌 랭킹</h2>
      <table>
        <thead><tr><th>#</th><th>교단</th><th className="n">영향력</th><th className="n">의심도</th></tr></thead>
        <tbody>
          {st.cults.map((c, i) => (
            <tr key={c.id} style={c.id === st.me?.id ? { fontWeight: 900, background: "var(--pkt)" } : undefined}>
              <td>{i + 1}</td>
              <td><span style={{ display: "inline-block", width: 10, height: 10, borderRadius: 2, background: c.id === st.me?.id ? "var(--pk)" : c.color, marginRight: 6 }} />{c.name}{c.status === "arrested" ? " (체포)" : ""}{c.ending ? ` · ${ENDING[c.ending]?.t ?? c.ending}` : ""}</td>
              <td className="n">{num(c.inf)}</td>
              <td className="n">{c.sus}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <p className="sm mut" style={{ marginTop: 10 }}>시즌 점수 = 남은 재산 + 영향력 × 1만. 마지막 날 합동 수사에서 의심도 50을 넘으면 1점당 체포 확률 +2%.</p>
    </div>
  );
}

function Hof({ st }: { st: State }) {
  if (!st.hof.length) return null;
  return (
    <div className="pan">
      <h2>교주 명예의 전당</h2>
      <table>
        <thead><tr><th>교주</th><th>교단</th><th>엔딩</th><th className="n">점수</th></tr></thead>
        <tbody>{st.hof.map((h, i) => <tr key={i}><td>{h.nick}</td><td>{h.cult}</td><td>{ENDING[h.ending]?.t ?? h.ending}</td><td className="n">{num(h.score)}</td></tr>)}</tbody>
      </table>
    </div>
  );
}

/* ---------- 시즌 결과 ---------- */
function Results({ st }: { st: State }) {
  const me = st.me;
  const e = me?.ending ? ENDING[me.ending] : null;
  const worth = me ? (me.ending === "arrest" ? (me.money + me.offshore) * 0.3 : me.ending === "flee" ? me.offshore : me.money + me.offshore) : 0;
  return (
    <div className="stack">
      {me && e ? (
        <div className="pan" style={{ borderTop: "8px solid var(--pk)" }}>
          <Coins n={14} />
          <p className="xs mut">신명일보 · 시즌 마지막 날</p>
          <span className="tag gold">{e.t}</span>
          <h2 style={{ fontFamily: "Nanum Myeongjo, serif", fontWeight: 800, fontSize: 28, marginTop: 10 }}>‘{me.name}’, {e.t}</h2>
          <p>{e.d}</p>
          <div className="kv" style={{ margin: "14px 0" }}>
            <div><span>시즌 점수</span><b>{num(me.score ?? 0)}</b></div>
            <div><span>남은 재산</span><b>{won(worth)}</b></div>
            <div><span>빚 3억</span><b>{worth >= me.debt ? "청산" : "못 갚음"}</b></div>
            <div><span>영향력</span><b>{num(me.inf)}</b></div>
          </div>
          <div className="news" style={{ marginBottom: 0 }}>
            <h4>신도들이 잃은 것</h4>
            <p style={{ fontFamily: "Noto Sans KR", fontSize: 15 }}>사연 이벤트로 받은 헌금 <b className="red">{won(me.harm)}</b> · 떠나거나 빼앗긴 신도 <b className="red">{num(me.lost_total)}명</b> · 간부·열성 신도 {me.cards.length}명의 누적 헌금 <b className="red">{won(me.cards.reduce((a, c) => a + c.give, 0))}</b></p>
          </div>
        </div>
      ) : (
        <div className="pan"><h2>시즌이 끝났습니다</h2><p>다음 시즌이 열리면 새 교단을 창립할 수 있습니다.</p></div>
      )}
      <Ranking st={st} />
      <Hof st={st} />
      <button className="btn gh" onClick={() => sb().auth.signOut()}>로그아웃</button>
    </div>
  );
}

/* ---------- 모달 ---------- */
function EventModal({ ctx, id, close }: { ctx: Ctx; id: number; close: () => void }) {
  const e = ctx.me.events.find(x => x.id === id);
  if (!e) return null;
  const t = EV[e.kind];
  if (!t) return null;
  return (
    <Modal close={close}>
      <span className={`tag ${t.crisis ? "red" : "gold"}`}>{t.crisis ? "위기" : "신도 사연"}</span>
      <h2 style={{ marginTop: 10 }}>{t.t}</h2>
      <p style={{ fontSize: 17 }}>{t.b(e.params)}</p>
      <div className="opts">
        {t.o.map((o, k) => {
          const dis = (o.cost !== undefined && ctx.me.money < o.cost) || (o.conn !== undefined && ctx.me.conn < o.conn);
          return (
            <B key={k} k={`ev${id}-${k}`} busy={ctx.busy} className={k === 0 ? "" : "gh"} disabled={dis}
              onClick={ev => ctx.act(`ev${id}-${k}`, "kt_event", { p_id: id, p_opt: k }, ev, () => close())}>
              {o.t}<small>{o.d(e.params)}</small>
            </B>
          );
        })}
      </div>
      <p className="sm mut" style={{ marginTop: 12 }}>결정하지 않으면 다음 하루 마감 때 “{t.o[t.def].t}”(으)로 처리된다.</p>
    </Modal>
  );
}

function Report({ me, close }: { me: Me; close: () => void }) {
  const byDay = useMemo(() => {
    const m = new Map<number, string[]>();
    const lines = me.unseen.length ? me.unseen : me.log.slice().reverse();
    lines.forEach(l => { if (!m.has(l.day)) m.set(l.day, []); m.get(l.day)!.push((l.kind === "hit" ? "🛡 " : "") + l.text); });
    return [...m.entries()].sort((a, b) => b[0] - a[0]);
  }, [me]);
  const rich = me.unseen.some(l => l.text.startsWith("헌금 +"));
  return (
    <Modal close={close}>
      {rich && <Coins />}
      <h2>자리를 비운 동안 일어난 일</h2>
      {!byDay.length && <p className="mut">새로운 소식이 없다.</p>}
      {byDay.map(([d, ls]) => (
        <div key={d}>
          <h3 style={{ marginTop: 12 }}>{d}일차 밤</h3>
          <ul>{ls.map((t, i) => <li key={i} className={t.startsWith("🛡") || /체포|수사|폭로|빼앗/.test(t) ? "red" : ""}>{t}</li>)}</ul>
        </div>
      ))}
      <div className="kv" style={{ marginTop: 12 }}>
        <div><span>헌금</span><b>{won(me.money)}</b></div>
        <div><span>신도</span><b>{num(me.total)}명</b></div>
        <div><span>의심도</span><b className={me.sus >= 60 ? "red" : ""}>{me.sus}</b></div>
        <div><span>결정할 일</span><b>{me.events.length}건</b></div>
      </div>
      <div className="opts"><button className="btn pk c" onClick={close}>오늘을 시작한다</button></div>
    </Modal>
  );
}
