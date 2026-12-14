const P = (d: React.ReactNode) => <svg viewBox="0 0 40 40" fill="currentColor" aria-hidden="true">{d}</svg>;

export const DICON: React.ReactNode[] = [
  P(<><path d="M6 18 20 8l14 10z" /><rect x="9" y="19" width="22" height="15" /><rect x="19" y="2" width="2" height="8" /><path d="M21 2h7l-2 3 2 3h-7z" /></>),
  P(<><rect x="4" y="10" width="9" height="26" /><rect x="15" y="4" width="10" height="32" /><rect x="27" y="14" width="9" height="22" /></>),
  P(<><path d="M4 14h32l-3 7H7z" /><rect x="8" y="21" width="3" height="15" /><rect x="29" y="21" width="3" height="15" /><rect x="13" y="26" width="14" height="10" /><path d="M4 14 8 6h24l4 8z" opacity=".5" /></>),
  P(<><rect x="4" y="16" width="8" height="20" /><rect x="14" y="3" width="10" height="33" /><rect x="26" y="10" width="10" height="26" /></>),
  P(<><path d="M4 36V20l8 5v-5l8 5v-5l8 5V8h6v28z" /><circle cx="31" cy="5" r="3" opacity=".5" /></>),
  P(<><path d="M6 24h28l-4 8H10z" /><rect x="19" y="8" width="2" height="16" /><path d="M21 8l9 12h-9z" /><path d="M2 36c4-3 8 3 12 0s8 3 12 0 8 3 12 0v3H2z" opacity=".6" /></>),
  P(<><path d="M10 16a10 10 0 0 1 20 0z" /><rect x="6" y="17" width="28" height="3" /><rect x="8" y="21" width="3" height="12" /><rect x="15" y="21" width="3" height="12" /><rect x="22" y="21" width="3" height="12" /><rect x="29" y="21" width="3" height="12" /><rect x="4" y="33" width="32" height="3" /></>),
  P(<><path d="M17 36 20 10l3 26z" /><circle cx="20" cy="9" r="3" /><path d="M11 4a12 12 0 0 0 0 12M29 4a12 12 0 0 1 0 12" stroke="currentColor" strokeWidth="2.5" fill="none" /></>),
  P(<><path d="M2 36 14 12l8 14 5-8 11 18z" /></>),
];

const T = (d: string) => <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d={d} /></svg>;
export const TICON: Record<string, React.ReactNode> = {
  hq: T("M3 11 12 3l9 8v10h-6v-6H9v6H3z"),
  city: T("M3 21V8l5-3v16zm7 0V3h5v18zm7 0v-9l4 2v7z"),
  fol: <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="9" cy="8" r="4" /><circle cx="17" cy="9" r="3" /><path d="M1 21c0-5 4-8 8-8s8 3 8 8zm16 0c0-3-1-5-3-6 4-1 9 1 9 6z" /></svg>,
  war: T("M4 3h4l9 9-4 4-9-9zm12 10 5 5-3 3-5-5z"),
  news: T("M3 4h15v16H5a2 2 0 0 1-2-2zm15 4h3v10a2 2 0 0 1-2 2h-1zM6 7v4h9V7zm0 6v2h9v-2zm0 4v1h9v-1z"),
};

export function Face({ size = 36 }: { size?: number }) {
  return (
    <svg viewBox="0 0 40 40" width={size} height={size} aria-hidden="true" style={{ flex: "none" }}>
      <circle cx="20" cy="20" r="19" fill="#ffc928" />
      <circle cx="20" cy="22" r="10" fill="#f1c29b" />
      <rect x="12" y="19" width="7" height="4" rx="1.5" fill="#17111a" />
      <rect x="21" y="19" width="7" height="4" rx="1.5" fill="#17111a" />
      <path d="M15 27q5 4 10 0" stroke="#17111a" strokeWidth="2" fill="none" />
    </svg>
  );
}

export function PosterArt() {
  return (
    <svg className="art" viewBox="0 0 400 360" role="img" aria-label="헌금함 앞에서 두 팔을 벌린 선글라스 교주">
      <g className="rays" stroke="#ffc928" strokeWidth="6" opacity=".45">
        {Array.from({ length: 12 }, (_, i) => {
          const a = (i / 12) * Math.PI * 2;
          return <line key={i} x1={200} y1={150} x2={200 + Math.cos(a) * 260} y2={150 + Math.sin(a) * 260} />;
        })}
      </g>
      <g className="halo">
        {[[200, 38], [150, 50], [250, 50], [118, 85], [282, 85]].map(([x, y], i) => (
          <g key={i}>
            <circle cx={x} cy={y} r="15" fill="#ffc928" stroke="#17111a" strokeWidth="3" />
            <text x={x} y={y + 6} textAnchor="middle" fontFamily="Black Han Sans" fontSize="15" fill="#17111a">₩</text>
          </g>
        ))}
      </g>
      <path d="M110 330 L150 175 Q200 160 250 175 L290 330 Z" fill="#fff" stroke="#17111a" strokeWidth="4" />
      <path d="M200 172 L200 330" stroke="#ffc928" strokeWidth="10" />
      <path d="M150 190 L70 120" stroke="#fff" strokeWidth="22" strokeLinecap="round" />
      <path d="M250 190 L330 120" stroke="#fff" strokeWidth="22" strokeLinecap="round" />
      <circle cx="66" cy="114" r="14" fill="#f1c29b" stroke="#17111a" strokeWidth="3" />
      <circle cx="334" cy="114" r="14" fill="#f1c29b" stroke="#17111a" strokeWidth="3" />
      <circle cx="200" cy="130" r="42" fill="#f1c29b" stroke="#17111a" strokeWidth="4" />
      <path d="M160 118 Q200 78 240 118 L240 104 Q200 70 160 104Z" fill="#17111a" />
      <rect x="168" y="120" width="28" height="15" rx="5" fill="#17111a" />
      <rect x="204" y="120" width="28" height="15" rx="5" fill="#17111a" />
      <rect x="194" y="124" width="12" height="4" fill="#17111a" />
      <path d="M180 150 Q200 166 222 148" stroke="#17111a" strokeWidth="4" fill="#fff" />
      <rect x="120" y="262" width="160" height="90" rx="6" fill="#17111a" />
      <rect x="170" y="276" width="60" height="8" rx="4" fill="#ffc928" />
      <text x="200" y="330" textAnchor="middle" fontFamily="Black Han Sans" fontSize="34" fill="#ffc928">헌금함</text>
      <g fill="#ffc928" stroke="#17111a" strokeWidth="2">
        <rect x="186" y="236" width="30" height="16" rx="2" transform="rotate(-12 200 244)" />
        <rect x="214" y="218" width="30" height="16" rx="2" transform="rotate(10 228 226)" />
      </g>
    </svg>
  );
}
