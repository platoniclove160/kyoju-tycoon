-- 교주 타이쿤 MVP: 테이블
-- 모든 게임 테이블은 API에 노출되지 않는 game 스키마에 둔다.
-- 브라우저는 public 스키마의 kt_* 함수(RPC)만 호출할 수 있다.

create schema if not exists game;

create table if not exists game.seasons (
  id          bigint generated always as identity primary key,
  name        text not null,
  start_at    timestamptz not null,
  end_at      timestamptz not null,
  day_hours   numeric not null default 6,      -- 게임 하루 = 실제 몇 시간
  total_days  int not null,                    -- 시즌 게임 일수
  cur_day     int not null default 0,          -- 지금까지 처리한 '하루 마감' 횟수
  status      text not null default 'active',  -- active | ended
  max_players int not null default 100,
  created_at  timestamptz not null default now()
);

create table if not exists game.players (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  nickname   text not null,
  created_at timestamptz not null default now()
);

create table if not exists game.cults (
  id          bigint generated always as identity primary key,
  season_id   bigint not null references game.seasons(id) on delete cascade,
  user_id     uuid references auth.users(id) on delete cascade,
  is_npc      boolean not null default false,
  name        text not null,
  leader      text not null default '',
  color       text not null,
  bg          text,
  w           int[] not null default '{0,0,0}',
  ax_m        int not null default 0,
  ax_f        int not null default 0,
  ax_h        int not null default 0,
  npc_ax      text,
  home        int[],
  money       numeric not null default 5000000,
  debt        numeric not null default 300000000,
  sus         numeric not null default 4,
  faith       numeric not null default 58,
  conn        int not null default 0,
  cons        int not null default 50,   -- 숨은 양심 수치 (클라이언트에 보내지 않음)
  fac         int not null default 0,
  sec_up      int not null default 0,
  ap          int not null default 5,
  shop        jsonb not null default '{}',
  fame        int not null default 0,
  shield      boolean not null default false,
  inv         int not null default 0,
  pd          int not null default 0,
  lawyer      int not null default 0,
  sue_days      int not null default 0,
  hide        int not null default 0,
  leavers     int not null default 0,
  lost_total  int not null default 0,
  harm        numeric not null default 0,
  celeb       boolean not null default false,
  offshore    numeric not null default 0,
  wb          boolean not null default false,
  flee        boolean not null default false,
  anger       jsonb not null default '{}',
  status      text not null default 'active',   -- active | arrested | ended
  ending      text,
  score       numeric,
  joined_day  int not null default 1,
  last_seen_log bigint not null default 0,
  created_at  timestamptz not null default now(),
  unique (season_id, user_id)
);
create index if not exists cults_season_idx on game.cults(season_id);

create table if not exists game.district_influence (
  cult_id   bigint not null references game.cults(id) on delete cascade,
  d         smallint not null check (d between 0 and 8),
  followers int not null default 0,
  protest   int not null default 0,
  primary key (cult_id, d)
);
create index if not exists di_d_idx on game.district_influence(d);

create table if not exists game.districts (
  season_id   bigint not null references game.seasons(id) on delete cascade,
  d           smallint not null check (d between 0 and 8),
  rep_cult_id bigint references game.cults(id) on delete set null,
  primary key (season_id, d)
);

-- 간부·열성 신도만 개별 행으로 관리한다
create table if not exists game.followers (
  id         bigint generated always as identity primary key,
  cult_id    bigint not null references game.cults(id) on delete cascade,
  name       text not null,
  age        int not null,
  job        text not null,
  story      text not null,
  faith      numeric not null,
  give       numeric not null default 0,
  joined_day int not null,
  rank       text not null default '열성'
);
create index if not exists followers_cult_idx on game.followers(cult_id);

create table if not exists game.events (
  id         bigint generated always as identity primary key,
  cult_id    bigint not null references game.cults(id) on delete cascade,
  kind       text not null,
  params     jsonb not null default '{}',
  day        int not null,
  created_at timestamptz not null default now()
);
create index if not exists events_cult_idx on game.events(cult_id);

create table if not exists game.actions_log (
  id         bigint generated always as identity primary key,
  cult_id    bigint not null references game.cults(id) on delete cascade,
  day        int not null,
  kind       text not null,       -- tick | hit | act
  text       text not null,
  created_at timestamptz not null default now()
);
create index if not exists log_cult_idx on game.actions_log(cult_id, id);

create table if not exists game.attacks (
  id          bigint generated always as identity primary key,
  season_id   bigint not null references game.seasons(id) on delete cascade,
  attacker_id bigint not null references game.cults(id) on delete cascade,
  target_id   bigint not null references game.cults(id) on delete cascade,
  kind        text not null,
  day         int not null,
  result      jsonb,
  created_at  timestamptz not null default now()
);
create index if not exists attacks_att_idx on game.attacks(attacker_id, day);
create index if not exists attacks_tgt_idx on game.attacks(target_id, day);

create table if not exists game.spies (
  attacker_id bigint not null references game.cults(id) on delete cascade,
  target_id   bigint not null references game.cults(id) on delete cascade,
  since_day   int not null,
  primary key (attacker_id, target_id)
);

create table if not exists game.evidence (
  id         bigint generated always as identity primary key,
  owner_id   bigint not null references game.cults(id) on delete cascade,
  target_id  bigint not null references game.cults(id) on delete cascade,
  type       text not null,
  created_at timestamptz not null default now()
);

create table if not exists game.news_items (
  id         bigint generated always as identity primary key,
  season_id  bigint not null references game.seasons(id) on delete cascade,
  day        int not null,
  cult_id    bigint references game.cults(id) on delete set null,
  headline   text not null,
  comments   jsonb not null default '[]',
  victim     text,
  created_at timestamptz not null default now()
);
create index if not exists news_season_idx on game.news_items(season_id, id desc);

create table if not exists game.hall_of_fame (
  id         bigint generated always as identity primary key,
  season_id  bigint not null references game.seasons(id) on delete cascade,
  user_id    uuid,
  nickname   text,
  cult_name  text not null,
  ending     text not null,
  score      numeric not null,
  created_at timestamptz not null default now()
);

-- 직접 접근 차단: RLS를 켜고 정책을 두지 않는다 (RPC 함수만 통로)
alter table game.seasons            enable row level security;
alter table game.players            enable row level security;
alter table game.cults              enable row level security;
alter table game.district_influence enable row level security;
alter table game.districts          enable row level security;
alter table game.followers          enable row level security;
alter table game.events             enable row level security;
alter table game.actions_log        enable row level security;
alter table game.attacks            enable row level security;
alter table game.spies              enable row level security;
alter table game.evidence           enable row level security;
alter table game.news_items         enable row level security;
alter table game.hall_of_fame       enable row level security;

revoke all on schema game from public;
