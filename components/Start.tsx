"use client";
import { useState } from "react";
import { sb } from "@/lib/supabase";
import { AXN, BG, W, axes, cultName } from "@/lib/data";
import type { State } from "@/lib/types";
import { PosterArt } from "./Icons";
import { useFx } from "./fx";

type Mode = "config" | "loading" | "login" | "wait" | "setup";

export default function Start({ mode, st, reload }: { mode: Mode; st?: State; reload?: () => Promise<void> }) {
  return (
    <section className="start">
      <div className="in">
        <div className="poster">
          <h1>교주 타이쿤</h1>
          <div className="sub">구원은 유료입니다</div>
          <blockquote>전직 다단계 강사, 빚 3억. 오늘부터 교주가 됩니다.</blockquote>
          <PosterArt />
          <p className="disc">이 게임의 모든 단체·인물·지명은 가상이며 풍자를 목적으로 합니다. 실존 종교·단체와 관계없습니다.</p>
        </div>
        <div className="setup">
          {mode === "config" && <Config />}
          {mode === "loading" && <div className="stack"><div className="skel" style={{ height: 32, width: "60%" }} /><div className="skel" style={{ height: 120 }} /><div className="skel" style={{ height: 48 }} /></div>}
          {mode === "login" && <Login />}
          {mode === "wait" && <Wait st={st!} />}
          {mode === "setup" && <Setup st={st!} reload={reload!} />}
        </div>
      </div>
    </section>
  );
}

function Config() {
  return (
    <div>
      <h2>설정이 필요합니다</h2>
      <p>환경변수 <code>NEXT_PUBLIC_SUPABASE_URL</code>과 <code>NEXT_PUBLIC_SUPABASE_ANON_KEY</code>를 넣고 다시 배포하세요. 자세한 방법은 저장소의 README에 있습니다.</p>
    </div>
  );
}

function Login() {
  const { toast } = useFx();
  const [email, setEmail] = useState("");
  const [sent, setSent] = useState(false);
  const [busy, setBusy] = useState(false);
  async function send(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    const { error } = await sb().auth.signInWithOtp({ email: email.trim(), options: { emailRedirectTo: window.location.origin } });
    setBusy(false);
    if (error) toast(error.message.includes("rate") ? "메일을 너무 자주 요청했어요. 잠시 뒤 다시 시도하세요." : error.message, true);
    else setSent(true);
  }
  if (sent) return (
    <div>
      <h2>메일함을 확인하세요</h2>
      <p><b>{email}</b>로 로그인 링크를 보냈습니다. 메일의 링크를 누르면 바로 교단 창립 화면으로 들어옵니다.</p>
      <p className="sm mut">메일이 안 보이면 스팸함도 확인해 주세요. 링크는 이 브라우저에서 열어야 합니다.</p>
      <button className="btn gh" onClick={() => setSent(false)}>다른 주소로 받기</button>
    </div>
  );
  return (
    <form onSubmit={send}>
      <h2>교주 등록</h2>
      <p className="mut">비밀번호 없이 이메일로 받은 링크를 눌러 로그인합니다.</p>
      <label className="sm" htmlFor="email"><b>이메일</b></label>
      <input id="email" className="field" type="email" required autoComplete="email" inputMode="email" placeholder="you@example.com"
        value={email} onChange={e => setEmail(e.target.value)} style={{ margin: "6px 0 12px" }} />
      <button className={`btn pk c ${busy ? "busy" : ""}`} style={{ width: "100%", fontSize: 18 }} disabled={busy}>로그인 링크 받기</button>
      <ul className="sm mut" style={{ paddingLeft: 18, marginTop: 16 }}>
        <li>같은 서버의 교주들과 9개 구역 신도를 두고 다툽니다.</li>
        <li>하루 2~3번, 10분 정도면 충분합니다. 접속하지 않는 동안에도 교단은 굴러갑니다.</li>
        <li>돈을 벌수록 의심도가 오릅니다. 100에 닿으면 수사가 시작됩니다.</li>
      </ul>
    </form>
  );
}

function Wait({ st }: { st: State }) {
  return (
    <div>
      <h2>아직 열린 시즌이 없습니다</h2>
      {st.next ? <p>다음 시즌 <b>{st.next.name}</b>은 {new Date(st.next.start_at).toLocaleString("ko-KR")}에 열립니다.</p>
        : <p>운영자가 시즌을 열면 여기서 바로 교단을 창립할 수 있습니다.</p>}
      <button className="btn gh" onClick={() => sb().auth.signOut()}>로그아웃</button>
    </div>
  );
}

function Setup({ st, reload }: { st: State; reload: () => Promise<void> }) {
  const { toast } = useFx();
  const [nick, setNick] = useState(st.nickname ?? "");
  const [bg, setBg] = useState<string | null>(null);
  const [w, setW] = useState([0, 2, 0]);
  const [busy, setBusy] = useState(false);
  const ax = axes(w);
  const s = st.season!;
  async function go() {
    if (nick.trim().length < 2) return toast("교주 이름을 2자 이상 적어 주세요", true);
    if (!bg) return toast("출신 배경을 골라 주세요", true);
    setBusy(true);
    const { error } = await sb().rpc("kt_join", { p_nick: nick.trim(), p_bg: bg, p_w: w });
    if (error) { setBusy(false); return toast(error.message, true); }
    await reload();
  }
  return (
    <div>
      <div className="row between" style={{ marginBottom: 6 }}>
        <h2 style={{ margin: 0 }}>교단 창립 신고서</h2>
        <span className="tag">{s.name} · {s.day}/{s.total_days}일차 · 교주 {s.players}/{s.max_players}명</span>
      </div>
      <p className="sm mut">늦게 들어와도 3일간 보호막이 있어 공격받지 않습니다.</p>

      <h3 style={{ marginTop: 14 }}>1. 교주 이름</h3>
      <input className="field" maxLength={12} value={nick} onChange={e => setNick(e.target.value)} placeholder="2~12자 (실존 종교명·혐오 표현 금지)" style={{ marginBottom: 18 }} />

      <h3>2. 출신 배경</h3>
      <div className="pick">
        {BG.map(b => <button key={b.id} aria-pressed={bg === b.id} onClick={() => setBg(b.id)}><b>{b.n}</b><span>{b.p}</span></button>)}
      </div>

      <h3>3. 교리 세 줄</h3>
      <div className="stack" style={{ marginBottom: 16 }}>
        {W.map((sl, si) => (
          <div key={si} className="row">
            {sl.map((x, i) => (
              <button key={i} className="pill" aria-pressed={w[si] === i} onClick={() => setW(v => v.map((y, k) => (k === si ? i : y)))}>{x.t}</button>
            ))}
          </div>
        ))}
      </div>
      <div className="preview">
        <span className="sm mut">교단명</span>
        <div className="bh" key={cultName(w)} style={{ animation: "pop .3s ease" }}>{cultName(w)}</div>
        <div className="ax" style={{ marginTop: 8 }}>{["m", "f", "h"].map(a => <i key={a}>{AXN[a]} {ax[a]}</i>)}</div>
        <p className="sm mut" style={{ margin: "8px 0 0" }}>신비: 기적 쇼↑ · 공포: 신앙도 유지↑ 의심도↑ · 힐링: 포교↑ 이탈↑</p>
      </div>
      <button className={`btn pk c ${busy ? "busy" : ""}`} style={{ width: "100%", fontSize: 18 }} onClick={go} disabled={busy}>교단 창립하기</button>
      <p className="xs mut" style={{ marginTop: 10 }}>지인 테스트 서버입니다. 후원·광고·결제는 없습니다.</p>
    </div>
  );
}
