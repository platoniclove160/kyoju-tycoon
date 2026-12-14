import type { EvP } from "./data";

export type Card = { id: number; name: string; age: number; job: string; story: string; faith: number; give: number; joined_day: number; rank: "간부" | "열성" };
export type Ev = { id: number; kind: string; params: EvP; day: number };
export type LogLine = { id: number; day: number; kind: "tick" | "hit" | "act"; text: string };

export type Me = {
  id: number; name: string; leader: string; color: string; bg: string; w: number[]; ax: Record<string, number>;
  money: number; debt: number; sus: number; faith: number; conn: number; fac: number; cap: number; fac_cost: number | null;
  sec: number; sec_up: number; ap: number; shop: Record<string, number>; fame: number; shield: boolean; inv: number; pd: number;
  lawyer: number; sue_days: number; hide: number; celeb: boolean; offshore: number; flee: boolean;
  status: "active" | "arrested" | "ended"; ending: string | null; score: number | null; harm: number; lost_total: number;
  joined_day: number; protected: boolean; total: number; inf: number; ncad: number; rank: number;
  fol: number[]; protest: number[]; attacks_today: number; hit_today: number[];
  cards: Card[]; events: Ev[]; evidence: { id: number; target: number; type: string }[]; spies: number[];
  unseen: LogLine[]; log: LogLine[];
};

export type Cult = {
  id: number; name: string; leader: string; color: string; npc: boolean; status: string; total: number; inf: number;
  sus: number; faith: number; sec: number; ax: string; protected: boolean; ending: string | null; score: number | null; fol: number[];
};

export type News = { id: number; day: number; cult: number | null; h: string; c: string[]; v: string | null };

export type State = {
  now: string;
  season: null | {
    id: number; name: string; day: number; total_days: number; day_hours: number; status: "active" | "ended";
    start_at: string; end_at: string; next_tick_at: string; players: number; max_players: number;
  };
  next?: { name: string; start_at: string } | null;
  nickname: string | null;
  me: Me | null;
  cults: Cult[];
  districts: { d: number; rep: number | null; used: number }[];
  news: News[];
  hof: { nick: string; cult: string; ending: string; score: number }[];
};
