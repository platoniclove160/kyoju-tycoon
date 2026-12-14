-- 교주 타이쿤 MVP: 브라우저가 부르는 RPC (public.kt_*)
-- 모두 security definer: 로그인한 사용자 본인의 교단만 바꿀 수 있다.

create or replace function game.me_lock() returns game.cults language plpgsql as $$
declare sid bigint; c game.cults;
begin
  if auth.uid() is null then raise exception '로그인이 필요하다'; end if;
  sid := game.active_season();
  if sid is null then raise exception '진행 중인 시즌이 없다'; end if;
  perform game.advance(sid);
  perform 1 from game.seasons where id = sid and status = 'active' for share;
  if not found then raise exception '시즌이 끝났다'; end if;
  select * into c from game.cults where season_id = sid and user_id = auth.uid() for update;
  if not found then raise exception '아직 교단이 없다'; end if;
  if c.status <> 'active' then raise exception '교주가 체포되어 아무것도 할 수 없다'; end if;
  return c;
end $$;

create or replace function game.need_ap(c game.cults) returns void language plpgsql as $$
begin
  if c.hide > 0 then raise exception '교주 잠적 중이라 아무것도 할 수 없다'; end if;
  if c.ap <= 0 then raise exception '행동력을 다 썼다. 다음 하루 마감 때 5 회복된다'; end if;
end $$;

-- ---------- 가입 ----------
create or replace function public.kt_join(p_nick text, p_bg text, p_w int[]) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare sid bigint; dday int; nm text; base text; i int := 1; col text; c game.cults; cid bigint; bad text;
  palette text[] := array['#c2185b','#7b1fa2','#0277bd','#2e7d32','#ef6c00','#5d4037','#00838f','#6a1b9a','#ad1457','#283593',
                          '#558b2f','#d84315','#4e342e','#00695c','#9e9d24','#1565c0','#6d4c41','#bf360c','#37474f','#827717'];
begin
  if auth.uid() is null then raise exception '로그인이 필요하다'; end if;
  sid := game.active_season();
  if sid is null then raise exception '진행 중인 시즌이 없다'; end if;
  perform game.advance(sid);
  if exists(select 1 from game.cults where season_id = sid and user_id = auth.uid()) then raise exception '이미 교단이 있다'; end if;
  if (select count(*) from game.cults where season_id = sid and not is_npc) >= (select max_players from game.seasons where id = sid) then
    raise exception '서버가 꽉 찼다';
  end if;
  p_nick := btrim(coalesce(p_nick, ''));
  if char_length(p_nick) < 2 or char_length(p_nick) > 12 then raise exception '교주 이름은 2~12자'; end if;
  foreach bad in array array['기독','천주','불교','이슬람','신천지','통일교','여호와','원불교','개신교','교회','성당','사찰','모르몬','하나님','예수','부처','알라','JMS','정명석','시발','씨발','병신','새끼','좆','장애인','틀딱','한남','김치녀'] loop
    if position(lower(bad) in lower(p_nick)) > 0 then raise exception '쓸 수 없는 이름이다 (실존 종교명·혐오 표현 금지)'; end if;
  end loop;
  if p_bg not in ('mlm','yt','ins','mag','aca','pol') then raise exception '잘못된 출신 배경'; end if;
  if array_length(p_w, 1) <> 3 or p_w[1] not between 0 and 5 or p_w[2] not between 0 and 5 or p_w[3] not between 0 and 5 then
    raise exception '잘못된 교리';
  end if;
  dday := game.day(sid);
  base := (game.word(0, p_w[1])->>'k') || (game.word(2, p_w[3])->>'k') || (game.word(1, p_w[2])->>'k');
  nm := base;
  while exists(select 1 from game.cults where season_id = sid and name = nm) loop
    i := i + 1; nm := base || ' 제' || i || '지부';
  end loop;
  select x into col from unnest(palette) x
  where x not in (select color from game.cults where season_id = sid) order by random() limit 1;
  insert into game.players(user_id, nickname) values (auth.uid(), p_nick)
  on conflict (user_id) do update set nickname = excluded.nickname;
  insert into game.cults(season_id, user_id, name, leader, color, bg, w, ax_m, ax_f, ax_h, conn, joined_day, money)
  values (sid, auth.uid(), nm, '교주 ' || p_nick, coalesce(col, '#c2185b'), p_bg, p_w,
    (select count(*) from generate_series(0, 2) s where game.word(s, p_w[s + 1])->>'a' = 'm'),
    (select count(*) from generate_series(0, 2) s where game.word(s, p_w[s + 1])->>'a' = 'f'),
    (select count(*) from generate_series(0, 2) s where game.word(s, p_w[s + 1])->>'a' = 'h'),
    case when p_bg = 'pol' then 2 else 0 end, dday, 5e6)
  returning id into cid;
  perform game.addfol(cid, 2, 20);
  select * into c from game.cults where id = cid;
  perform game.spawn_story(c, dday);
  perform game.news(sid, dday, cid, '[신장개업] 구도심 상가 2층에 ‘' || nm || '’ 간판… “구원은 선착순”', null, '처음엔 무료 차 한 잔 준다고 해서 들어갔어요.');
  perform game.log(cid, dday, 'act', '‘' || nm || '’ 창립. 빚 3억, 신도 20명으로 시작한다');
  return jsonb_build_object('id', cid, 'name', nm);
end $$;

-- ---------- 포교 ----------
create or replace function public.kt_recruit(p_d int, p_ch text) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; cj jsonb; dday int; cost numeric; tot int; cap int; ncad int; base numeric; m numeric;
  note text := ''; x float; rem int; g int; pop int; prot int;
begin
  c := game.me_lock(); perform game.need_ap(c); dday := game.day(c.season_id);
  cj := game.chan(p_ch);
  if cj is null or p_d is null or p_d < 0 or p_d > 8 then raise exception '잘못된 요청'; end if;
  cost := (cj->>'cost')::numeric;
  if c.money < cost then raise exception '헌금이 모자란다'; end if;
  tot := game.tot(c.id); cap := game.fac_cap(c.fac);
  if tot >= cap then raise exception '%이(가) 꽉 찼다. 시설을 넓혀야 한다', game.fac_name(c.fac); end if;
  c.money := c.money - cost; c.ap := c.ap - 1; ncad := game.ncad(c.id);
  base := case when p_ch = 'ref' then 6 + tot * 0.05 + ncad * 20 else (cj->>'in')::numeric end;
  select coalesce(max(protest), 0) into prot from game.district_influence where cult_id = c.id and d = p_d;
  m := game.chmult(p_d, p_ch) * (1 + 0.15 * game.axv(c, game.d_ax(p_d))) * (1 + 0.08 * c.ax_h)
       * case when game.is_rep(c.season_id, p_d, c.id) then 1.2 else 1 end
       * case when prot > 0 then 0.5 else 1 end * (1 + 0.04 * ncad);
  if c.bg = 'mlm' and p_ch = 'ref' then m := m * 1.3; end if;
  if c.bg = 'yt' and p_ch = 'sns' then m := m * 1.5; end if;
  if p_ch = 'sns' then
    x := random();
    if x < 0.25 + (case when c.shop ? 'yt' then 0.1 else 0 end) then
      m := m * 3.5; note := '바이럴 대박!';
      perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ 힐링 명언 숏폼 조회수 200만… 댓글 “눈물 났다” vs “이거 그 교단 아님?”');
    elsif x > 0.8 then
      m := m * 0.15; note := '조롱 댓글만 달렸다'; c.sus := game.addsus(c, 2);
      perform game.news(c.season_id, dday, c.id, '“우주의 기운이 통장으로”… ‘' || c.name || '’ 숏폼, 밈으로 박제',
        array['ㅋㅋㅋㅋ 이거 우리 엄마 단톡방에 돌던데','통장으로 오는 기운이면 나도 믿음']);
    end if;
  end if;
  pop := game.d_pop(p_d);
  rem := greatest(0, pop - game.in_d(c.season_id, p_d));
  g := round(base * m * game.rnd(0.8, 1.2) * least(1, rem::numeric / pop * 1.5));
  g := greatest(0, least(g, rem, cap - tot));
  if tot + g > 0 then c.faith := (c.faith * tot + (cj->>'sf')::numeric * g) / (tot + g); end if;
  perform game.addfol(c.id, p_d, g);
  c.sus := game.addsus(c, (cj->>'sus')::numeric * game.d_sus(p_d));
  if p_ch = 'celeb' then
    c.celeb := true;
    perform game.news(c.season_id, dday, c.id, '톱배우 A씨, ‘' || c.name || '’ 행사 포착… 소속사 “개인 신앙”');
  end if;
  perform game.save(c);
  perform game.check_cards(c, dday);
  return jsonb_build_object('gain', g, 'note', note, 'district', game.d_name(p_d));
end $$;

-- ---------- 예배·집회·기적 쇼 ----------
create or replace function public.kt_worship(p_kind text) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; dday int; v numeric; ok boolean; msg text;
begin
  c := game.me_lock(); perform game.need_ap(c); dday := game.day(c.season_id);
  if p_kind = 's' then
    v := 6 * case when c.bg = 'aca' then 1.3 else 1 end;
    c.faith := game.clamp(c.faith + v, 0, 100); msg := '교리 강의 — 신앙도 +' || round(v);
  elsif p_kind = 'r' then
    if c.money < 3e6 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 3e6; c.faith := game.clamp(c.faith + 13, 0, 100); c.sus := game.addsus(c, 1);
    msg := '부흥 집회 — 신앙도 +13';
  elsif p_kind = 'm' then
    if c.money < 1e6 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 1e6;
    ok := random() < 0.5 + 0.07 * c.ax_m + case when c.bg = 'mag' then 0.2 else 0 end;
    if ok then
      c.faith := game.clamp(c.faith + 20, 0, 100); c.fame := c.fame + 40;
      msg := '기적 쇼 성공! 신앙도 +20, 영향력 +40';
      perform game.news(c.season_id, dday, c.id, '“휠체어에서 일어났다” ‘' || c.name || '’ 기적 쇼 영상 확산… 의사협회 “연출 의심”');
    else
      c.faith := game.clamp(c.faith - 8, 0, 100); c.sus := game.addsus(c, 6);
      msg := '기적 쇼 실패… 신앙도 −8, 의심도 +6';
      perform game.news(c.season_id, dday, c.id, '기적 쇼 도중 줄 끊어져… 공중부양하던 ‘' || c.name || '’ 교주 ‘쿵’',
        array['줄이 보이는데 왜 믿음? ㅋㅋ','저 줄도 축복받은 줄이래요']);
    end if;
  else raise exception '잘못된 요청'; end if;
  c.ap := c.ap - 1;
  perform game.save(c);
  return jsonb_build_object('msg', msg, 'ok', coalesce(ok, true));
end $$;

create or replace function public.kt_promote(p_id bigint) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; f record;
begin
  c := game.me_lock();
  select * into f from game.followers where id = p_id and cult_id = c.id;
  if not found or f.rank <> '열성' then raise exception '임명할 수 없다'; end if;
  if f.faith < 60 then raise exception '신앙도 60 이상만 간부가 될 수 있다'; end if;
  if game.ncad(c.id) >= c.fac + 2 then raise exception '간부 자리는 %개까지 (시설을 넓히면 늘어난다)', c.fac + 2; end if;
  update game.followers set rank = '간부', faith = least(100, faith + 5) where id = p_id;
  return jsonb_build_object('msg', f.name || '님이 간부가 되었다');
end $$;

create or replace function public.kt_check() returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; msg text := '간부 충성도 점검 — 간부 신앙도 +12'; dday int;
begin
  c := game.me_lock(); perform game.need_ap(c); dday := game.day(c.season_id);
  c.ap := c.ap - 1;
  update game.followers set faith = least(100, faith + 12) where cult_id = c.id and rank = '간부';
  if not c.shield and random() < 0.35 + 0.08 * game.sec(c) then
    c.shield := true; msg := msg || ' / 위장 신도를 찾아내 이중 스파이로 돌렸다';
  end if;
  if c.pd > 0 and random() < 0.25 + 0.1 * game.sec(c) then
    c.pd := 0; msg := msg || ' / 잠입한 탐사보도 PD를 찾아냈다';
    perform game.news(c.season_id, dday, c.id, '탐사보도팀 ‘' || c.name || '’ 잠입 취재 무산… 교단 “신도인 줄 알았는데 서운”', null, null, true);
  end if;
  perform game.save(c);
  return jsonb_build_object('msg', msg);
end $$;

-- ---------- 돈벌이·시설·보안 ----------
create or replace function public.kt_buy(p_item text) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; it jsonb; dday int;
begin
  c := game.me_lock(); dday := game.day(c.season_id);
  it := game.shop(p_item);
  if it is null then raise exception '잘못된 요청'; end if;
  if c.shop ? p_item then raise exception '이미 운영 중이다'; end if;
  if c.money < (it->>'cost')::numeric then raise exception '헌금이 모자란다'; end if;
  c.money := c.money - (it->>'cost')::numeric;
  c.shop := c.shop || jsonb_build_object(p_item, dday);
  c.sus := game.addsus(c, 1);
  if p_item = 'water' then
    perform game.news(c.season_id, dday, c.id, '[단독] ‘' || c.name || '’ 축복 생수 원가 300원… 신도들 “기운이 다르다”');
  elsif p_item = 'yt' then
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ 유튜브 개설… 첫 영상 제목 “여러분의 통장은 안녕하십니까”');
  else
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’, ' || (it->>'n') || ' 사업 진출… “봉사자들이 자발적으로 무급 근무”');
  end if;
  perform game.save(c);
  return jsonb_build_object('msg', (it->>'n') || ' 개시');
end $$;

create or replace function public.kt_facility() returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; cost numeric; dday int;
begin
  c := game.me_lock(); dday := game.day(c.season_id);
  cost := game.fac_cost(c);
  if cost is null then raise exception '이미 최고 단계다'; end if;
  if c.money < cost then raise exception '헌금이 모자란다'; end if;
  c.money := c.money - cost; c.fac := c.fac + 1; c.sus := game.addsus(c, 5);
  perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ ' || game.fac_name(c.fac) || ' 완공… 주민 “밤에도 번쩍번쩍”');
  perform game.save(c);
  return jsonb_build_object('msg', game.fac_name(c.fac) || ' 완공!');
end $$;

create or replace function public.kt_secup() returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults;
begin
  c := game.me_lock();
  if c.sec_up >= 3 then raise exception '보안 투자는 3번까지다'; end if;
  if c.money < 1e7 then raise exception '헌금이 모자란다'; end if;
  c.money := c.money - 1e7; c.sec_up := c.sec_up + 1;
  perform game.save(c);
  return jsonb_build_object('msg', '보안 등급 ' || game.sec(c));
end $$;

-- ---------- 위기 대응 ----------
create or replace function public.kt_crisis(p_kind text) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; dday int; msg text; f record;
begin
  c := game.me_lock(); dday := game.day(c.season_id);
  case p_kind
  when 'lawyer' then
    if c.pd = 0 then raise exception '지금 막을 보도가 없다'; end if;
    if c.money < 5e6 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 5e6; c.lawyer := c.lawyer + 2; msg := '변호사 선임 — 방송이 2일 늦춰진다';
  when 'sue' then
    if c.sue_days > 0 then raise exception '이미 소송 중이다'; end if;
    if c.money < 1e7 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 1e7; c.sue_days := 3; msg := '언론 소송 — 3일간 의심도가 오르지 않는다';
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’, 언론사 상대 10억 소송… “명예훼손”');
  when 'don1' then
    if c.money < 1e7 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 1e7; c.sus := game.clamp(c.sus - 12, 0, 100); msg := '기부 쇼 — 의심도 −12';
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ 연탄 1만 장 기부… 사진 촬영만 3시간', array['이미지 세탁 ㅋㅋ','그래도 연탄은 연탄이지']);
  when 'don2' then
    if c.money < 5e7 then raise exception '헌금이 모자란다'; end if;
    c.money := c.money - 5e7; c.sus := game.clamp(c.sus - 30, 0, 100); msg := '통 큰 기부 쇼 — 의심도 −30';
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ 장학금 5천만원 전달식… 시장도 참석',
      array['정치인들은 표 되면 어디든 감','장학금 출처가 헌금이면 그건 무슨 돈임?']);
  when 'cut' then
    select id, name into f from game.followers where cult_id = c.id and rank = '간부' order by faith limit 1;
    if not found then raise exception '자를 간부가 없다'; end if;
    delete from game.followers where id = f.id;
    c.sus := game.clamp(c.sus - 25, 0, 100); c.cons := greatest(0, c.cons - 4);
    if random() < 0.4 then c.wb := true; end if;
    msg := f.name || ' 간부에게 모든 책임을 넘겼다 — 의심도 −25';
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ “모든 비리는 간부 ' || f.name || '의 독단”… 교주는 몰랐다', null, f.name || ': 시키는 대로 했을 뿐인데요.');
  when 'conn' then
    if c.conn < 3 then raise exception '인맥이 3 이상 필요하다'; end if;
    c.conn := c.conn - 3; c.sus := game.clamp(c.sus - 15, 0, 100); msg := '인맥 동원 — 의심도 −15';
  when 'hide' then
    if c.hide > 0 then raise exception '이미 잠적 중이다'; end if;
    c.hide := 3; c.ap := 0; msg := '교주 잠적 — 3일간 아무것도 못 하고 의심도가 빠르게 내려간다';
    perform game.news(c.season_id, dday, c.id, '‘' || c.name || '’ 교주 돌연 ‘기도 칩거’… 신도들 “곧 돌아오실 것”');
  else raise exception '잘못된 요청';
  end case;
  perform game.save(c);
  return jsonb_build_object('msg', msg);
end $$;

create or replace function public.kt_event(p_id bigint, p_opt int) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; e record;
begin
  c := game.me_lock();
  select * into e from game.events where id = p_id and cult_id = c.id;
  if not found then raise exception '이미 지나간 일이다'; end if;
  c := game.ev_apply(c, e.kind, e.params, p_opt, game.day(c.season_id));
  delete from game.events where id = p_id;
  perform game.save(c);
  return jsonb_build_object('msg', game.ev_title(e.kind));
end $$;

-- ---------- 폭로전 ----------
create or replace function game.atk_check(c game.cults, t game.cults, dday int) returns void language plpgsql as $$
begin
  perform game.need_ap(c);
  if dday <= c.joined_day + 2 then raise exception '신규 교주 보호막(3일) 동안에는 공격할 수 없다'; end if;
  if t.id is null or t.season_id <> c.season_id or t.id = c.id then raise exception '잘못된 상대'; end if;
  if t.status <> 'active' then raise exception '이미 무너진 교단이다'; end if;
  if dday <= t.joined_day + 2 then raise exception '상대는 신규 교주 보호막 중이다'; end if;
  if (select count(*) from game.attacks where attacker_id = c.id and day = dday) >= 3 then raise exception '공격은 하루 3회까지다'; end if;
  if exists(select 1 from game.attacks where attacker_id = c.id and target_id = t.id and day = dday) then
    raise exception '같은 상대는 하루 1회만 공격할 수 있다';
  end if;
end $$;

create or replace function game.after_attack(c game.cults, t game.cults, kind text, dday int, res jsonb) returns void language plpgsql as $$
begin
  insert into game.attacks(season_id, attacker_id, target_id, kind, day, result) values (c.season_id, c.id, t.id, kind, dday, res);
  if t.is_npc then
    update game.cults set anger = jsonb_set(anger, array[c.id::text], to_jsonb(coalesce((anger->>c.id::text)::int, 0) + 1)) where id = t.id;
  end if;
end $$;

create or replace function public.kt_spy(p_target bigint) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; t game.cults; dday int; msg text; ev text; okp numeric;
begin
  c := game.me_lock(); dday := game.day(c.season_id);
  select * into t from game.cults where id = p_target for update;
  perform game.atk_check(c, t, dday);
  if exists(select 1 from game.spies where attacker_id = c.id and target_id = t.id) then raise exception '이미 위장 신도가 들어가 있다'; end if;
  if c.money < 3e6 then raise exception '헌금이 모자란다'; end if;
  c.money := c.money - 3e6; c.ap := c.ap - 1;
  if t.shield then
    ev := game.pick(game.evd());
    t.shield := false; perform game.save(t);
    insert into game.evidence(owner_id, target_id, type) values (t.id, c.id, ev);
    perform game.log(t.id, dday, 'hit', c.name || '의 위장 신도를 이중 스파이로 역이용! ‘' || ev || '’ 확보');
    msg := '잠입 실패 — 이중 스파이에게 역이용당했다';
  else
    okp := game.clamp(0.85 - 0.1 * game.sec(t), 0.25, 0.85);
    if random() < okp then
      insert into game.spies(attacker_id, target_id, since_day) values (c.id, t.id, dday);
      msg := t.name || '에 위장 신도 잠입 성공. 하루 마감마다 비리 자료를 모은다';
    else
      msg := '잠입 실패 — 들켜서 쫓겨났다';
      perform game.log(t.id, dday, 'hit', c.name || '이(가) 보낸 위장 신도를 쫓아냈다');
      perform game.news(c.season_id, dday, t.id, '‘' || t.name || '’ “‘' || c.name || '’이 위장 신도 보내” 주장', null, null, true);
    end if;
  end if;
  perform game.after_attack(c, t, 'spy', dday, jsonb_build_object('msg', msg));
  perform game.save(c);
  return jsonb_build_object('msg', msg);
end $$;

create or replace function public.kt_leak(p_evidence bigint, p_outlet text) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; t game.cults; e record; dday int; w numeric; v numeric; n int; msg text; bd int;
begin
  c := game.me_lock(); dday := game.day(c.season_id);
  select * into e from game.evidence where id = p_evidence and owner_id = c.id;
  if not found then raise exception '그런 자료가 없다'; end if;
  if p_outlet not in ('press','tax','mom') then raise exception '잘못된 제보처'; end if;
  select * into t from game.cults where id = e.target_id for update;
  perform game.atk_check(c, t, dday);
  delete from game.evidence where id = e.id;
  c.ap := c.ap - 1;
  w := case when game.inf(t) * 3 < game.inf(c) then 0.3 else 1 end;
  if random() < 0.07 * game.sec(t) then
    msg := t.name || '의 보안팀이 제보를 막았다';
    perform game.log(t.id, dday, 'hit', c.name || '의 ' || e.type || ' 제보를 보안팀이 막았다');
  elsif p_outlet = 'press' then
    v := round(12 * case when t.sus >= 60 then 1.5 else 1 end * case when game.fol(c.id, 7) >= 50 then 1.3 else 1 end * w);
    t.sus := game.addsus(t, v);
    msg := '언론 제보 — ' || t.name || ' 의심도 +' || v;
    perform game.news(c.season_id, dday, t.id, '[단독] ‘' || t.name || '’ ' || e.type || ' 입수… ' || t.leader || ' “조작된 자료”');
    perform game.log(t.id, dday, 'hit', c.name || '의 언론 제보(' || e.type || '): 의심도 +' || v);
  elsif p_outlet = 'tax' then
    v := round(t.money * 0.3 * w);
    t.money := t.money - v; t.sus := game.addsus(t, 4);
    msg := '국세청 제보 — ' || t.name || ' 헌금 −' || game.won(v);
    perform game.news(c.season_id, dday, t.id, '국세청, ‘' || t.name || '’ 세무조사 착수… 추징 ' || game.won(v) || ' 전망');
    perform game.log(t.id, dday, 'hit', c.name || '의 국세청 제보: 헌금 −' || game.won(v));
  else
    bd := game.biggest(t.id);
    update game.district_influence set protest = greatest(protest, 4) where cult_id = t.id and d in (1, bd);
    n := least(round(game.fol(t.id, 1) * 0.15 * w), round(game.tot(t.id) * 0.15))::int;
    if n > 0 then perform game.addfol(t.id, 1, -n); t.lost_total := t.lost_total + n; end if;
    t.sus := game.addsus(t, 3);
    msg := '맘카페 제보 — ' || t.name || ' 포교 마비, 신도 −' || n;
    perform game.news(c.season_id, dday, t.id, '해오름 맘카페 “‘' || t.name || '’ 조심하세요” 글 조회수 폭발',
      array['저희 아파트 엘리베이터에도 전단 붙어있었어요','공유합니다 ㅠㅠ']);
    perform game.log(t.id, dday, 'hit', c.name || '의 맘카페 제보: 시위로 포교 마비, 신도 −' || n);
  end if;
  perform game.save(t);
  perform game.after_attack(c, t, 'leak', dday, jsonb_build_object('outlet', p_outlet, 'msg', msg));
  perform game.save(c);
  return jsonb_build_object('msg', msg);
end $$;

-- ---------- 심판기: 도피 자금 ----------
create or replace function public.kt_offshore(p_amount numeric) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults; v numeric;
begin
  c := game.me_lock();
  if game.day(c.season_id) <= game.total_days(c.season_id) - 7 then raise exception '도피 자금은 심판기에만 옮길 수 있다'; end if;
  v := case when p_amount is null or p_amount < 0 then c.money else least(c.money, p_amount) end;
  if v <= 0 then raise exception '옮길 헌금이 없다'; end if;
  c.money := c.money - v; c.offshore := c.offshore + v;
  c.sus := game.addsus(c, least(10, 2 + v / 5e7));
  perform game.save(c);
  return jsonb_build_object('msg', '해외 계좌로 ' || game.won(v) || ' 이체');
end $$;

create or replace function public.kt_flee(p_on boolean) returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare c game.cults;
begin
  c := game.me_lock();
  c.flee := coalesce(p_on, false);
  perform game.save(c);
  return jsonb_build_object('msg', case when c.flee then '합동 수사 직전 해외로 뜰 준비를 했다 (해외 계좌 1억원 이상 필요)' else '끝까지 버티기로 했다' end);
end $$;

create or replace function public.kt_seen() returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare sid bigint;
begin
  sid := coalesce(game.active_season(), (select id from game.seasons order by start_at desc limit 1));
  update game.cults set last_seen_log = coalesce((select max(id) from game.actions_log l where l.cult_id = cults.id), 0)
  where season_id = sid and user_id = auth.uid();
  return '{}'::jsonb;
end $$;

-- ---------- 상태 한 번에 읽기 ----------
create or replace function public.kt_state() returns jsonb
language plpgsql security definer set search_path = pg_catalog, public as $$
declare sid bigint; s game.seasons; c game.cults; dday int; me jsonb := null; res jsonb; myinf int;
begin
  sid := game.active_season();
  if sid is null then sid := (select id from game.seasons where start_at <= now() order by start_at desc limit 1); end if;
  if sid is null then
    return jsonb_build_object('season', null, 'nickname', (select nickname from game.players where user_id = auth.uid()),
      'next', (select jsonb_build_object('name', name, 'start_at', start_at) from game.seasons where start_at > now() order by start_at limit 1));
  end if;
  perform game.advance(sid);
  select * into s from game.seasons where id = sid;
  dday := least(s.cur_day + 1, s.total_days);
  select * into c from game.cults where season_id = sid and user_id = auth.uid();
  if found then
    myinf := game.inf(c);
    me := jsonb_build_object(
      'id', c.id, 'name', c.name, 'leader', c.leader, 'color', c.color, 'bg', c.bg, 'w', to_jsonb(c.w),
      'ax', jsonb_build_object('m', c.ax_m, 'f', c.ax_f, 'h', c.ax_h),
      'money', c.money, 'debt', c.debt, 'sus', round(c.sus, 1), 'faith', round(c.faith, 1), 'conn', c.conn,
      'fac', c.fac, 'cap', game.fac_cap(c.fac), 'fac_cost', game.fac_cost(c), 'sec', game.sec(c), 'sec_up', c.sec_up,
      'ap', c.ap, 'shop', c.shop, 'fame', c.fame, 'shield', c.shield, 'inv', c.inv, 'pd', c.pd, 'lawyer', c.lawyer,
      'sue_days', c.sue_days, 'hide', c.hide, 'celeb', c.celeb, 'offshore', c.offshore, 'flee', c.flee,
      'status', c.status, 'ending', c.ending, 'score', c.score, 'harm', c.harm, 'lost_total', c.lost_total,
      'joined_day', c.joined_day, 'protected', dday <= c.joined_day + 2,
      'total', game.tot(c.id), 'inf', myinf, 'ncad', game.ncad(c.id),
      'rank', 1 + (select count(*) from game.cults o where o.season_id = sid and o.id <> c.id and o.status <> 'arrested' and game.inf(o) > myinf),
      'fol', (select jsonb_agg(game.fol(c.id, g) order by g) from generate_series(0, 8) g),
      'protest', (select jsonb_agg(coalesce((select protest from game.district_influence where cult_id = c.id and d = g), 0) order by g) from generate_series(0, 8) g),
      'attacks_today', (select count(*) from game.attacks where attacker_id = c.id and day = dday),
      'hit_today', coalesce((select jsonb_agg(distinct target_id) from game.attacks where attacker_id = c.id and day = dday), '[]'),
      'cards', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'age', age, 'job', job, 'story', story,
                 'faith', round(faith), 'give', give, 'joined_day', joined_day, 'rank', rank) order by rank desc, give desc)
                 from game.followers where cult_id = c.id), '[]'),
      'events', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'kind', kind, 'params', params, 'day', day) order by id)
                 from game.events where cult_id = c.id), '[]'),
      'evidence', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'target', e.target_id, 'type', e.type) order by e.id)
                 from game.evidence e where e.owner_id = c.id), '[]'),
      'spies', coalesce((select jsonb_agg(target_id) from game.spies where attacker_id = c.id), '[]'),
      'unseen', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'day', day, 'kind', kind, 'text', text) order by id)
                 from (select * from game.actions_log where cult_id = c.id and id > c.last_seen_log order by id desc limit 80) x), '[]'),
      'log', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'day', day, 'kind', kind, 'text', text) order by id desc)
                 from (select * from game.actions_log where cult_id = c.id and kind in ('hit','act') order by id desc limit 15) x), '[]')
    );
  end if;
  res := jsonb_build_object(
    'now', now(),
    'season', jsonb_build_object('id', s.id, 'name', s.name, 'day', dday, 'total_days', s.total_days, 'day_hours', s.day_hours,
      'status', s.status, 'start_at', s.start_at, 'end_at', s.end_at,
      'next_tick_at', s.start_at + make_interval(secs => (s.cur_day + 1) * s.day_hours * 3600),
      'players', (select count(*) from game.cults where season_id = sid and not is_npc), 'max_players', s.max_players),
    'nickname', (select nickname from game.players where user_id = auth.uid()),
    'me', me,
    'cults', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name, 'leader', o.leader, 'color', o.color,
               'npc', o.is_npc, 'status', o.status, 'total', game.tot(o.id), 'inf', game.inf(o), 'sus', round(o.sus),
               'faith', round(o.faith), 'sec', game.sec(o), 'ax', coalesce(o.npc_ax, case when o.ax_m >= o.ax_f and o.ax_m >= o.ax_h then 'm' when o.ax_f >= o.ax_h then 'f' else 'h' end),
               'protected', dday <= o.joined_day + 2, 'ending', o.ending, 'score', o.score,
               'fol', (select jsonb_agg(game.fol(o.id, g) order by g) from generate_series(0, 8) g)) order by game.inf(o) desc)
             from game.cults o where o.season_id = sid), '[]'),
    'districts', (select jsonb_agg(jsonb_build_object('d', d, 'rep', rep_cult_id, 'used', game.in_d(sid, d)) order by d) from game.districts where season_id = sid),
    'news', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'day', day, 'cult', cult_id, 'h', headline, 'c', comments, 'v', victim) order by id desc)
             from (select * from game.news_items where season_id = sid order by id desc limit 40) x), '[]'),
    'hof', coalesce((select jsonb_agg(jsonb_build_object('nick', nickname, 'cult', cult_name, 'ending', ending, 'score', score) order by score desc)
             from (select * from game.hall_of_fame order by score desc limit 10) x), '[]')
  );
  return res;
end $$;

-- ---------- 권한 ----------
revoke all on all functions in schema game from public;
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname like 'kt\_%' loop
    execute 'revoke all on function ' || f || ' from public';
    begin execute 'revoke all on function ' || f || ' from anon'; exception when undefined_object then null; end;
    begin execute 'grant execute on function ' || f || ' to authenticated'; exception when undefined_object then null; end;
  end loop;
end $$;
