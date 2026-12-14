-- 교주 타이쿤 MVP: 게임 규칙 (서버 권위)
-- 수치는 밸런싱 전 초안이다. 배열 인덱스는 구역 번호 d(0~8)+1.

-- ---------- 도우미 ----------
create or replace function game.clamp(x numeric, lo numeric, hi numeric) returns numeric
language sql immutable as $$ select greatest(lo, least(hi, x)) $$;

create or replace function game.rnd(a numeric, b numeric) returns numeric
language sql volatile as $$ select a + random()::numeric * (b - a) $$;

create or replace function game.pick(a text[]) returns text
language sql volatile as $$ select a[1 + floor(random() * array_length(a, 1))::int] $$;

create or replace function game.won(x numeric) returns text
language sql immutable as $$
  select case
    when abs(x) >= 1e8 then rtrim(rtrim(to_char(x / 1e8, 'FM9999990.00'), '0'), '.') || '억원'
    when abs(x) >= 1e4 then to_char(round(x / 1e4), 'FM999,999,990') || '만원'
    else to_char(round(x), 'FM999,990') || '원' end
$$;

-- ---------- 고정 데이터 ----------
create or replace function game.d_pop(d int) returns int language sql immutable as
$$ select (array[4000,3500,3000,1200,3000,2000,1200,1500,800])[d+1] $$;
create or replace function game.d_don(d int) returns numeric language sql immutable as
$$ select (array[4000,17000,5500,34000,9500,8500,14000,13000,7000])[d+1]::numeric $$;
create or replace function game.d_ax(d int) returns text language sql immutable as
$$ select (array['h','f','f','m','h','m','f','h','m'])[d+1] $$;
create or replace function game.d_churn(d int) returns numeric language sql immutable as
$$ select (array[1.6,1,0.8,1,1,1,0.9,1.1,0.8])[d+1]::numeric $$;
create or replace function game.d_sus(d int) returns numeric language sql immutable as
$$ select (array[1,1.5,1,1.8,1,0.9,1.2,1.5,0.8])[d+1]::numeric $$;
create or replace function game.d_name(d int) returns text language sql immutable as
$$ select (array['청운 대학가','해오름 신도시','구도심 장터','금빛 업무지구','철길 공단','갈매 항구','시청 관청가','방송타운','백운 산자락'])[d+1] $$;

create or replace function game.fac_cap(l int) returns int language sql immutable as
$$ select (array[400,1300,3200,7500,16000])[l+1] $$;
create or replace function game.fac_base_cost(l int) returns numeric language sql immutable as
$$ select (array[0,15000000,50000000,150000000,400000000])[l+1]::numeric $$;
create or replace function game.fac_name(l int) returns text language sql immutable as
$$ select (array['상가 2층 기도실','단독 성전','기도원','대성전','성지 테마파크'])[l+1] $$;

create or replace function game.chan(ch text) returns jsonb language sql immutable as $$
  select ('{
    "street":{"n":"길거리 설문조사","cost":100000,"in":30,"sus":0.4,"sf":46},
    "club":{"n":"대학가 동아리 위장","cost":500000,"in":70,"sus":1.2,"sf":36},
    "sns":{"n":"SNS 숏폼","cost":800000,"in":70,"sus":1.2,"sf":46},
    "camp":{"n":"무료 힐링 캠프","cost":3000000,"in":95,"sus":0.5,"sf":64},
    "celeb":{"n":"연예인 신도 영입","cost":20000000,"in":450,"sus":5,"sf":55},
    "ref":{"n":"지인 추천","cost":0,"in":0,"sus":0.8,"sf":46}}'::jsonb) -> ch
$$;

create or replace function game.chmult(d int, ch text) returns numeric language sql immutable as $$
  select coalesce(case d
    when 0 then case ch when 'sns' then 1.5 when 'club' then 2 end
    when 1 then case ch when 'camp' then 1.3 when 'sns' then 1.2 end
    when 2 then case ch when 'ref' then 1.8 when 'street' then 1.3 when 'sns' then 0.4 end
    when 3 then case ch when 'celeb' then 1.6 end
    when 4 then case ch when 'street' then 1.2 end
    when 5 then case ch when 'camp' then 1.3 end
    when 7 then case ch when 'sns' then 1.4 end
    when 8 then case ch when 'camp' then 1.2 end
  end, 1)::numeric
$$;

create or replace function game.shop(it text) returns jsonb language sql immutable as $$
  select ('{
    "water":{"n":"축복 생수","cost":5000000,"per":2500,"sus":0.6},
    "cal":{"n":"교주 어록 달력","cost":3000000,"per":1500,"sus":0.3},
    "pillow":{"n":"기운 베개","cost":12000000,"per":4000,"sus":0.8},
    "cafe":{"n":"교단 카페","cost":30000000,"flat":2200000,"sus":0.3,"tax":1},
    "food":{"n":"유기농 식품점","cost":60000000,"flat":4800000,"sus":0.5,"tax":1},
    "estate":{"n":"부동산","cost":160000000,"flat":15000000,"sus":1,"tax":2},
    "yt":{"n":"교단 유튜브 채널","cost":10000000,"per":900,"sus":0.6}}'::jsonb) -> it
$$;

-- 교리 단어: [슬롯][번호] = {k: 교단명 조각, a: 성향}
create or replace function game.word(s int, i int) returns jsonb language sql immutable as $$
  select ('[
    [{"k":"파동","a":"m"},{"k":"별빛","a":"m"},{"k":"조상","a":"f"},{"k":"종말","a":"f"},{"k":"마음","a":"h"},{"k":"숨결","a":"h"}],
    [{"k":"회","a":"m"},{"k":"원","a":"m"},{"k":"회","a":"f"},{"k":"당","a":"f"},{"k":"원","a":"h"},{"k":"협회","a":"h"}],
    [{"k":"저축","a":"f"},{"k":"적금","a":"f"},{"k":"부적","a":"m"},{"k":"투자","a":"m"},{"k":"포옹","a":"h"},{"k":"눈물","a":"h"}]
  ]'::jsonb) -> s -> i
$$;

create or replace function game.evd() returns text[] language sql immutable as
$$ select array['굿즈 원가표','교주 외제차 사진','간부 녹취','헌금 장부 사본','성전 건축 견적서','교주 학력 위조 증거','기적 쇼 소품 영수증'] $$;

create or replace function game.cmts() returns text[] language sql immutable as $$ select array[
 '우리 동네에도 있음ㄷㄷ 설문조사하자고 했음','나는 절대 안 속음 ㅋㅋ (축복 생수 2박스 주문함)','이걸 왜 이제 보도함? 조회수 나올 때까지 기다렸냐',
 '시의원 행사 사진에 저 교주 있던데','기운이 다르다는 건 인정','신도들 탓하지 마세요. 외로운 사람 노린 거임','종교는 세금 안 낸다며? 부럽다',
 '다음 주엔 또 다른 데 나오겠지','기자님 후속 보도 언제 나옴?','정치인들은 표 되면 어디든 감','저런 데 가는 사람들 이해가 안 감 (본인도 사주 봄)','교주 선글라스 어디 거임?'] $$;

create or replace function game.victims() returns text[] language sql immutable as $$ select array[
 '퇴직금 4천만 원을 냈습니다. 아내 얼굴을 못 보겠어요.','엄마가 3년째 명절에 안 와요.','대학 휴학계 낸 거, 부모님은 아직 모르세요.',
 '전세금 빼서 냈어요. 지금은 고시원에 살아요.','봉사한다고 주말마다 나갔는데, 그사이 애가 다 컸더라고요.','외로워서 갔어요. 거기선 다들 제 이름을 불러줬거든요.',
 '카드값 돌려막기 중입니다. 그래도 헌금은 냈어요.','남편이 데리러 왔을 때 문을 안 열어줬어요. 후회해요.','축복 생수 값으로 한 달 월급이 나갔어요.',
 '“의심하는 것도 죄”라고 해서 아무것도 못 물어봤어요.'] $$;

create or replace function game.stories() returns text[] language sql immutable as $$ select array[
 '남편과 사별한 뒤 혼자 지낸다','취업 준비가 4년째다','이혼 소송 중이다','아이를 혼자 키운다','명예퇴직 뒤 갈 곳이 없다',
 '서울에서 내려와 아는 사람이 없다','빚 독촉 전화에 시달린다','어머니 병간호로 지쳐 있다','회사에서 따돌림을 당했다','가게가 석 달째 적자다'] $$;

create or replace function game.person() returns jsonb language sql volatile as $$
  select jsonb_build_object(
    'n', game.pick(array['김','이','박','최','정','강','조','윤','장','임','한','오','서','신','권','황','안','송','류','홍'])
         || game.pick(array['미숙','영호','지훈','순자','정희','민재','은영','상철','하은','경수','옥순','태식','수빈','명자','동훈','보람','현주','춘자','재석','다은']),
    'a', 21 + floor(random() * 52)::int,
    'j', game.pick(array['식당 사장','택배 기사','간호조무사','취업준비생','은퇴 교사','편의점 점주','콜센터 상담원','대학생','공장 교대조','보험 설계사','미용사','건물 경비원','학원 강사','요양보호사']))
$$;

-- ---------- 집계 ----------
create or replace function game.tot(cid bigint) returns int language sql stable as
$$ select coalesce(sum(followers), 0)::int from game.district_influence where cult_id = cid $$;

create or replace function game.fol(cid bigint, dd int) returns int language sql stable as
$$ select coalesce((select followers from game.district_influence where cult_id = cid and d = dd), 0) $$;

create or replace function game.in_d(sid bigint, dd int) returns int language sql stable as $$
  select coalesce(sum(di.followers), 0)::int
  from game.district_influence di join game.cults c on c.id = di.cult_id
  where c.season_id = sid and c.status = 'active' and di.d = dd
$$;

create or replace function game.addfol(cid bigint, dd int, n int) returns void language sql as $$
  insert into game.district_influence(cult_id, d, followers) values (cid, dd, greatest(0, n))
  on conflict (cult_id, d) do update set followers = greatest(0, game.district_influence.followers + n)
$$;

create or replace function game.ncad(cid bigint) returns int language sql stable as
$$ select count(*)::int from game.followers where cult_id = cid and rank = '간부' $$;

create or replace function game.inf(c game.cults) returns int language sql stable as $$
  select (game.tot(c.id) + game.ncad(c.id) * 30 + c.fac * 150
          + case when c.shop ? 'yt' then 200 else 0 end
          + game.fol(c.id, 7) + c.fame)::int
$$;

create or replace function game.sec(c game.cults) returns int language sql immutable as
$$ select c.fac + c.sec_up $$;

create or replace function game.axv(c game.cults, a text) returns int language sql immutable as
$$ select case a when 'm' then c.ax_m when 'f' then c.ax_f else c.ax_h end $$;

create or replace function game.biggest(cid bigint) returns int language sql stable as
$$ select coalesce((select d from game.district_influence where cult_id = cid order by followers desc limit 1), 2) $$;

create or replace function game.addsus(c game.cults, x numeric) returns numeric language sql immutable as
$$ select case when x > 0 and c.sue_days > 0 then c.sus else game.clamp(c.sus + x, 0, 100) end $$;

create or replace function game.day(sid bigint) returns int language sql stable as
$$ select cur_day + 1 from game.seasons where id = sid $$;

create or replace function game.total_days(sid bigint) returns int language sql stable as
$$ select total_days from game.seasons where id = sid $$;

create or replace function game.is_rep(sid bigint, dd int, cid bigint) returns boolean language sql stable as
$$ select exists(select 1 from game.districts where season_id = sid and d = dd and rep_cult_id = cid) $$;

create or replace function game.fac_cost(c game.cults) returns numeric language sql stable as $$
  select case when c.fac >= 4 then null else round(game.fac_base_cost(c.fac + 1) * (1
    - case when game.is_rep(c.season_id, 4, c.id) then 0.15 else 0 end
    - case when game.is_rep(c.season_id, 5, c.id) then 0.15 else 0 end
    - case when game.is_rep(c.season_id, 8, c.id) then 0.10 else 0 end)) end
$$;

-- ---------- 기록 ----------
create or replace function game.news(sid bigint, dday int, cid bigint, h text,
  cm text[] default null, v text default null, novictim boolean default false) returns void
language plpgsql as $$
declare a text; b text;
begin
  if cm is null then
    a := game.pick(game.cmts()); b := game.pick(game.cmts());
    cm := case when a = b then array[a] else array[a, b] end;
  end if;
  insert into game.news_items(season_id, day, cult_id, headline, comments, victim)
  values (sid, dday, cid, h, to_jsonb(cm),
          case when novictim then null else coalesce(v, game.pick(game.victims())) end);
end $$;

create or replace function game.log(cid bigint, dday int, k text, t text) returns void language sql as
$$ insert into game.actions_log(cult_id, day, kind, text) values (cid, dday, k, t) $$;

create or replace function game.save(c game.cults) returns void language plpgsql as $$
begin
  update game.cults set
    name = c.name, money = c.money, sus = c.sus, faith = c.faith, conn = c.conn, cons = c.cons,
    fac = c.fac, sec_up = c.sec_up, ap = c.ap, shop = c.shop, fame = c.fame, shield = c.shield,
    inv = c.inv, pd = c.pd, lawyer = c.lawyer, sue_days = c.sue_days, hide = c.hide, leavers = c.leavers,
    lost_total = c.lost_total, harm = c.harm, celeb = c.celeb, offshore = c.offshore, wb = c.wb,
    flee = c.flee, anger = c.anger, status = c.status, ending = c.ending, score = c.score,
    last_seen_log = c.last_seen_log
  where id = c.id;
end $$;

-- ---------- 신도 카드 ----------
create or replace function game.check_cards(c game.cults, dday int) returns void language plpgsql as $$
declare n int; t int; p jsonb;
begin
  select count(*) into n from game.followers where cult_id = c.id;
  t := game.tot(c.id);
  while n < 14 and t >= 90 + 140 * n loop
    p := game.person();
    insert into game.followers(cult_id, name, age, job, story, faith, joined_day)
    values (c.id, p->>'n', (p->>'a')::int, p->>'j', game.pick(game.stories()), game.rnd(62, 80), dday);
    n := n + 1;
  end loop;
end $$;

-- ---------- 신도 사연 이벤트 ----------
create or replace function game.ev_title(k text) returns text language sql immutable as $$
  select case k
    when 'savings' then '적금을 깨겠다는 신도' when 'student' then '휴학하고 전도하겠다는 대학생'
    when 'family' then '아들이 엄마를 데리러 왔다' when 'jeonse' then '전세 보증금을 내겠다는 부부'
    when 'sick' then '병원 대신 기도를 원하는 신도' when 'retire' then '퇴직금을 통째로 내겠다는 신도'
    when 'grandma' then '손주 용돈까지 내는 할머니' when 'overwork' then '봉사하다 쓰러진 신도'
    when 'lonely' then '매일 찾아오는 외로운 신도' when 'embezzle' then '헌금을 빼돌린 간부'
    when 'reporter' then '기자 출신 신도의 홍보 제안' when 'tax' then '국세청 세무조사 통보' else k end
$$;

create or replace function game.ev_def(k text) returns int language sql immutable as $$
  select case k when 'retire' then 2 when 'family' then 0 when 'grandma' then 0 when 'lonely' then 0
                when 'embezzle' then 0 else 1 end
$$;

create or replace function game.spawn_story(c game.cults, dday int) returns void language plpgsql as $$
declare kinds text[] := array['savings','student','family','jeonse','sick','retire','grandma','overwork','lonely','reporter'];
        k text; p jsonb; lo numeric; hi numeric;
begin
  if game.ncad(c.id) > 0 then kinds := kinds || 'embezzle'::text; end if;
  k := game.pick(kinds);
  p := game.person();
  lo := case k when 'savings' then 8e6 when 'jeonse' then 3e7 when 'retire' then 4e7 when 'grandma' then 3e5 when 'embezzle' then 5e6 end;
  hi := case k when 'savings' then 2e7 when 'jeonse' then 6e7 when 'retire' then 8e7 when 'grandma' then 8e5 when 'embezzle' then 1.5e7 end;
  if lo is not null then p := p || jsonb_build_object('m', round(game.rnd(lo, hi) / 1e5) * 1e5); end if;
  p := p || jsonb_build_object('s', game.pick(game.stories()));
  insert into game.events(cult_id, kind, params, day) values (c.id, k, p, dday);
end $$;

create or replace function game.ev_apply(c game.cults, k text, p jsonb, o int, dday int) returns game.cults
language plpgsql as $$
declare m numeric := coalesce((p->>'m')::numeric, 0); x numeric;
begin
  case k
  when 'savings' then
    if o = 0 then c.money := c.money + m; c.harm := c.harm + m; c.cons := c.cons - 8;
    else c.faith := c.faith - 2; c.cons := c.cons + 5; end if;
  when 'student' then
    if o = 0 then perform game.addfol(c.id, 0, greatest(0, least(30, game.fac_cap(c.fac) - game.tot(c.id)))); c.cons := c.cons - 6;
    else c.faith := c.faith - 1; c.cons := c.cons + 5; end if;
  when 'family' then
    if o = 0 then c.sus := game.addsus(c, 3); c.cons := c.cons - 10; c.faith := c.faith + 2;
    elsif o = 1 then perform game.addfol(c.id, game.biggest(c.id), -1); c.faith := c.faith - 1; c.cons := c.cons + 7;
    else
      if c.money < 1e6 then raise exception '헌금이 모자란다'; end if;
      c.money := c.money - 1e6; c.cons := c.cons + 9;
    end if;
  when 'jeonse' then
    if o = 0 then c.money := c.money + m; c.harm := c.harm + m; c.cons := c.cons - 14; c.sus := game.addsus(c, 2);
    else c.faith := c.faith - 2; c.cons := c.cons + 6; end if;
  when 'sick' then
    if o = 0 then c.faith := c.faith + 5; c.sus := game.addsus(c, 6); c.cons := c.cons - 16;
    else c.faith := c.faith - 3; c.cons := c.cons + 9; end if;
  when 'retire' then
    if o = 0 then c.money := c.money + m; c.harm := c.harm + m; c.cons := c.cons - 12;
    elsif o = 1 then c.money := c.money + m / 2; c.harm := c.harm + m / 2; c.cons := c.cons - 5;
    else c.faith := c.faith - 2; c.cons := c.cons + 5; end if;
  when 'grandma' then
    if o = 0 then c.money := c.money + m; c.harm := c.harm + m; c.cons := c.cons - 5;
    else c.faith := c.faith + 1; c.cons := c.cons + 5; end if;
  when 'overwork' then
    if o = 0 then
      if c.money < 3e6 then raise exception '헌금이 모자란다'; end if;
      c.money := c.money - 3e6; c.cons := c.cons + 7;
    else c.faith := c.faith + 2; c.sus := game.addsus(c, 3); c.cons := c.cons - 10; end if;
  when 'lonely' then
    if o = 0 then c.money := c.money + 2e6; c.harm := c.harm + 2e6; c.cons := c.cons - 6;
    else c.faith := c.faith + 2; c.cons := c.cons + 5; end if;
  when 'embezzle' then
    if o = 0 then c.sus := game.addsus(c, 4); c.cons := c.cons - 4;
    else
      c.faith := c.faith - 6; c.sus := game.clamp(c.sus - 3, 0, 100); c.cons := c.cons + 4;
      delete from game.followers where id = (select id from game.followers where cult_id = c.id and rank = '간부' order by faith limit 1);
    end if;
  when 'reporter' then
    if o = 0 then
      if c.money < 5e6 then raise exception '헌금이 모자란다'; end if;
      c.money := c.money - 5e6; c.fame := c.fame + 150;
    end if;
  when 'tax' then
    if o = 0 then
      if c.conn < 2 then raise exception '인맥이 2 이상 필요하다'; end if;
      c.conn := c.conn - 2;
      perform game.news(c.season_id, dday, c.id, '세무조사 착수 직전 돌연 ‘보류’… ‘' || c.name || '’ 관계자 “기도의 힘”');
    else
      x := round(c.money * 0.3); c.money := c.money - x;
      perform game.news(c.season_id, dday, c.id, '[단독] ‘' || c.name || '’ 세금 ' || game.won(x) || ' 추징… “헌금은 저축이라더니”');
    end if;
  else raise exception '알 수 없는 이벤트';
  end case;
  if o < 0 or o > 2 or (o = 2 and k not in ('family','retire')) then raise exception '잘못된 선택'; end if;
  c.faith := game.clamp(c.faith, 0, 100);
  c.cons := game.clamp(c.cons, 0, 100);
  return c;
end $$;

-- ---------- 하루 마감: 플레이어 교단 ----------
create or replace function game.tick_player(cid bigint, k int, td int) returns void language plpgsql as $$
declare
  c game.cults; r record; e record; tot int; ncad int;
  don numeric := 0; shopinc numeric := 0; ssus numeric := 0; taxw int := 0; biz numeric := 0;
  it jsonb; key text; v numeric; nrep int; dsx numeric; lost int := 0; rate numeric; vi int; t text;
  L text[] := '{}';
begin
  select * into c from game.cults where id = cid for update;
  if c.status <> 'active' then return; end if;
  tot := game.tot(cid); ncad := game.ncad(cid);

  -- 헌금
  for r in select di.d, di.followers, di.protest, coalesce(ds.rep_cult_id = cid, false) as rep
           from game.district_influence di
           left join game.districts ds on ds.season_id = c.season_id and ds.d = di.d
           where di.cult_id = cid loop
    don := don + r.followers * game.d_don(r.d) * (c.faith / 100)
               * case when r.rep then 1.2 else 1 end * case when r.protest > 0 then 0.7 else 1 end;
  end loop;
  don := don * (1 + 0.04 * ncad) * (1 + 0.1 * c.fac)
             * case when c.bg = 'ins' then 1.25 else 1 end * case when c.hide > 0 then 0.5 else 1 end;
  for key in select jsonb_object_keys(c.shop) loop
    it := game.shop(key);
    continue when it is null;
    v := coalesce((it->>'flat')::numeric, (it->>'per')::numeric * tot * c.faith / 100);
    shopinc := shopinc + v; ssus := ssus + (it->>'sus')::numeric;
    if it ? 'tax' then taxw := taxw + (it->>'tax')::int; biz := biz + v; end if;
  end loop;
  c.money := c.money + round(don + shopinc);
  L := array_append(L, '헌금 +' || game.won(don) || case when shopinc > 0 then ' · 굿즈·사업 +' || game.won(shopinc) else '' end);
  update game.followers set give = give + round(game.rnd(0.6, 1.4) * case when rank = '간부' then 2.5 else 1 end * 12 * (5500 * faith / 100))
  where cult_id = cid;

  -- 의심도
  select count(*) into nrep from game.districts where season_id = c.season_id and rep_cult_id = cid;
  dsx := ssus + case when nrep > 0 then 2 + 0.5 * (nrep - 1) else 0 end + c.fac * 0.3
         + case when c.celeb then 1 else 0 end + c.ax_f * 0.4;
  if k > td - 7 then dsx := dsx + 5; L := array_append(L, '심판기 수사 압박: 의심도 +5'); end if;
  if c.hide > 0 then dsx := -10; c.hide := c.hide - 1; end if;
  c.sus := game.addsus(c, dsx);
  if c.sue_days > 0 then
    c.sue_days := c.sue_days - 1;
    if c.sue_days = 0 then
      if random() < 0.4 then
        c.sus := game.clamp(c.sus + 15, 0, 100);
        perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 언론 소송 패소… 법원 “보도 내용 상당 부분 사실”');
        L := array_append(L, '언론 소송 패소: 의심도 +15');
      else
        perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 언론 소송 일부 승소… 기사 제목 수정', null, null, true);
        L := array_append(L, '언론 소송 일부 승소');
      end if;
    end if;
  end if;

  -- 신앙도와 이탈
  c.faith := game.clamp(c.faith - (3 - c.ax_f * 0.6), 0, 100);
  rate := case when c.faith < 30 then 0.08 else 0.012 * (100 - c.faith) / 50 end + c.ax_h * 0.004;
  for r in select d, followers from game.district_influence where cult_id = cid and followers > 0 loop
    vi := round(r.followers * rate * game.d_churn(r.d) * game.rnd(0.7, 1.3));
    if vi > 0 then
      update game.district_influence set followers = greatest(0, followers - vi) where cult_id = cid and d = r.d;
      lost := lost + vi;
    end if;
  end loop;
  if lost > 0 then
    c.leavers := c.leavers + lost; c.lost_total := c.lost_total + lost;
    c.sus := game.addsus(c, lost / 40.0);
    L := array_append(L, '신도 ' || lost || '명 이탈 (신앙도 ' || round(c.faith) || ')');
  end if;
  update game.followers set faith = game.clamp(faith + (c.faith + 12 - faith) * 0.15 + game.rnd(-4, 3), 0, 100) where cult_id = cid;

  -- 인맥
  if game.fol(cid, 6) >= 60 and random() < 0.35 and c.conn < 10 then c.conn := c.conn + 1; L := array_append(L, '관청가 신도 덕에 인맥 +1'); end if;
  if game.fol(cid, 3) >= 60 and random() < 0.2 and c.conn < 10 then c.conn := c.conn + 1; L := array_append(L, '업무지구 거물 신도 덕에 인맥 +1'); end if;

  -- 위장 신도
  for r in select s.target_id, t2.name as tname, t2.status as tst, t2.fac + t2.sec_up as tsec
           from game.spies s join game.cults t2 on t2.id = s.target_id where s.attacker_id = cid loop
    if r.tst <> 'active' then
      delete from game.spies where attacker_id = cid and target_id = r.target_id;
    elsif random() < 0.07 * (r.tsec + 1) then
      delete from game.spies where attacker_id = cid and target_id = r.target_id;
      L := array_append(L, r.tname || '에 심은 위장 신도가 들켰다');
      perform game.log(r.target_id, k, 'hit', c.name || '의 위장 신도를 찾아내 쫓아냈다');
    elsif random() < 0.6 then
      t := game.pick(game.evd());
      insert into game.evidence(owner_id, target_id, type) values (cid, r.target_id, t);
      L := array_append(L, '위장 신도가 ' || r.tname || '의 ‘' || t || '’를 빼냈다');
    end if;
  end loop;

  -- 위기
  if c.wb then
    c.wb := false; c.sus := game.addsus(c, 12);
    perform game.news(c.season_id, k, cid, '잘린 간부의 폭로 “교주가 다 시켰다”… 녹취 공개');
    L := array_append(L, '잘린 간부가 내부 고발자가 됐다: 의심도 +12');
  end if;
  if c.pd > 0 then
    if c.lawyer > 0 then c.lawyer := c.lawyer - 1; L := array_append(L, '변호사가 방송을 하루 늦췄다');
    else
      c.pd := c.pd - 1;
      if c.pd = 0 then
        c.sus := game.addsus(c, 25); c.faith := game.clamp(c.faith - 8, 0, 100);
        perform game.news(c.season_id, k, cid, '[탐사보도] 잠입 3주, ‘' || c.name || '’의 민낯… “헌금 안 내면 지옥”',
          array['방송 보고 엄마한테 전화함','이 정도면 다큐가 아니라 코미디']);
        L := array_append(L, '탐사보도 방송: 의심도 +25, 신앙도 −8');
      else L := array_append(L, '탐사보도 방송까지 ' || c.pd || '일'); end if;
    end if;
  elsif c.sus >= 60 and random() < 0.3 then
    c.pd := 3;
    perform game.news(c.season_id, k, cid, '“신도로 위장해 들어갔다” 방송사 탐사보도팀 ‘' || c.name || '’ 잠입설', null, null, true);
    L := array_append(L, '탐사보도 PD가 잠입했다는 소문 (3일 뒤 방송)');
  end if;
  if c.leavers >= 160 then
    vi := game.biggest(cid);
    update game.district_influence set protest = 5 where cult_id = cid and d = vi;
    c.leavers := c.leavers - 160;
    perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 피해자 가족모임, ' || game.d_name(vi) || '에서 시위… “우리 엄마 돌려내라”',
      null, '아빠가 집을 담보로 대출받은 걸 장례식 날 알았어요.');
    L := array_append(L, '피해자 가족모임 시위: ' || game.d_name(vi) || ' 포교·헌금 5일간 감소');
  end if;
  select id, name into r from game.followers where cult_id = cid and rank = '간부' and faith < 35 limit 1;
  if found and random() < 0.35 then
    delete from game.followers where id = r.id;
    c.sus := game.addsus(c, 12);
    perform game.news(c.season_id, k, cid, '전직 간부 ' || r.name || ' “교주가 시킨 대로 했다”… ‘' || c.name || '’ 내부 자료 공개');
    L := array_append(L, '내부 고발자 발생 (' || r.name || '): 의심도 +12');
  end if;
  if random() < 0.02 + 0.01 * (select count(*) from jsonb_object_keys(c.shop)) then
    c.faith := game.clamp(c.faith - 15, 0, 100); c.sus := game.addsus(c, 5);
    perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 교주, 신도 헌금으로 수입차 3대… “기도용 차량”',
      array['기도용 차량 ㅋㅋㅋ 나도 출근용 기도 차 필요','신도들 버스 타고 다니는데?']);
    L := array_append(L, '교주 스캔들: 신앙도 −15');
  end if;
  if c.celeb and random() < 0.06 then
    c.celeb := false; c.sus := game.addsus(c, 10); c.faith := game.clamp(c.faith - 10, 0, 100);
    perform game.news(c.season_id, k, cid, '톱배우 A씨 음주운전… 차 안에서 ‘' || c.name || '’ 어록 달력 발견');
    L := array_append(L, '연예인 신도 스캔들: 의심도 +10');
  end if;
  if c.sus >= 30 and c.sus < 60 and random() < 0.22 then
    c.sus := game.addsus(c, 2);
    perform game.news(c.season_id, k, cid, '[신명일보 단신] ‘' || c.name || '’ 관련 문의 잇따라', array['우리 동네에도 있음ㄷㄷ 설문조사하자고 했음']);
    L := array_append(L, '지역 언론 단신: 의심도 +2');
  end if;
  if c.bg = 'yt' and random() < 0.2 then c.faith := game.clamp(c.faith - 3, 0, 100); L := array_append(L, '옛 유튜브 채널에 악플 폭탄: 신앙도 −3'); end if;

  -- 처리하지 않은 사연은 기본 선택으로
  for e in select * from game.events where cult_id = cid and day <= k loop
    begin
      c := game.ev_apply(c, e.kind, e.params, game.ev_def(e.kind), k);
      L := array_append(L, '방치한 일 “' || game.ev_title(e.kind) || '” → 기본 선택으로 처리');
    exception when others then null;
    end;
    delete from game.events where id = e.id;
  end loop;

  -- 수사
  if c.inv > 0 then
    if c.sus < 85 then
      c.inv := 0;
      perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 수사 ‘무혐의’ 종결… 신도들 “역시”', null, null, true);
      L := array_append(L, '수사가 무혐의로 끝났다');
    else
      c.inv := c.inv - 1;
      if c.inv = 0 then
        c.status := 'arrested';
        perform game.news(c.season_id, k, cid, '[포토] ‘' || c.name || '’ 교주 포토라인… “신도들께 죄송, 억울하다”');
        L := array_append(L, '교주가 체포되었다. 이번 시즌은 여기까지다');
      else L := array_append(L, '수사 진행 중 — ' || c.inv || '일 안에 의심도를 85 아래로'); end if;
    end if;
  elsif c.sus >= 100 then
    c.inv := 3;
    perform game.news(c.season_id, k, cid, '[속보] 경찰, ‘' || c.name || '’ 압수수색… 교주 출국금지');
    L := array_append(L, '수사 개시! 3일 안에 의심도를 85 아래로 못 내리면 체포');
  end if;

  -- 다음 날 준비
  c.ap := case when c.hide > 0 then 0 else least(10, c.ap + 5) end;
  update game.district_influence set protest = greatest(0, protest - 1) where cult_id = cid and protest > 0;
  if c.status = 'active' then
    if random() < 0.75 then perform game.spawn_story(c, k + 1); end if;
    if taxw > 0 and biz > 0 and random() < 0.035 * taxw then
      insert into game.events(cult_id, kind, params, day) values (cid, 'tax', '{}', k + 1);
    end if;
  end if;
  if k + 1 = td - 6 then L := array_append(L, '심판기 시작 — 해외 계좌로 도피 자금을 빼돌릴 수 있다'); end if;

  foreach t in array L loop perform game.log(cid, k, 'tick', t); end loop;
  perform game.save(c);
  perform game.check_cards(c, k + 1);
end $$;

-- ---------- 하루 마감: NPC 교단 ----------
create or replace function game.tick_npc(cid bigint, k int) returns void language plpgsql as $$
declare
  c game.cults; tg game.cults; dd int; rem int; g int; tot int; ttot int; p numeric; maxanger numeric := 0;
  tid bigint; v numeric; n int; rate numeric; slow boolean; ev text; o record;
begin
  select * into c from game.cults where id = cid for update;
  if c.status <> 'active' then return; end if;
  slow := exists(select 1 from game.district_influence where cult_id = cid and protest > 0);
  foreach dd in array array[c.home[1], c.home[2], floor(random() * 9)::int] loop
    rem := greatest(0, game.d_pop(dd) - game.in_d(c.season_id, dd));
    g := least(rem, round(game.rnd(10, 28) * (1 + k / 8.0) * case when slow then 0.5 else 1 end
                         * case when game.d_ax(dd) = c.npc_ax then 1.15 else 1 end));
    perform game.addfol(cid, dd, g);
  end loop;
  tot := game.tot(cid);
  c.money := c.money + round(tot * game.rnd(5000, 9000));
  c.sus := game.clamp(c.sus + game.rnd(0.5, 2.6), 0, 100);
  c.faith := game.clamp(c.faith + game.rnd(-3, 3), 30, 85);
  update game.district_influence set protest = greatest(0, protest - 1) where cult_id = cid and protest > 0;
  c.fac := case when tot < 500 then 1 when tot < 1500 then 2 when tot < 4000 then 3 else 4 end;
  if c.sus > 68 and random() < 0.4 then
    c.sus := c.sus - game.rnd(12, 22); c.money := round(c.money * 0.85);
    perform game.news(c.season_id, k, cid, '‘' || c.name || '’ 불우이웃 성금 기탁… “우연히 수사 앞두고”', null, null, true);
  end if;
  if c.sus >= 100 then
    c.inv := c.inv + 1;
    if c.inv >= 3 then
      c.status := 'arrested';
      perform game.news(c.season_id, k, cid, '[속보] ‘' || c.name || '’ ' || c.leader || ' 체포… 신도들 “돈 돌려달라”');
      delete from game.district_influence where cult_id = cid;
      perform game.save(c);
      return;
    end if;
  else c.inv := 0; end if;

  -- 공격
  select coalesce(max(value::numeric), 0) into maxanger from jsonb_each_text(c.anger);
  p := 0.07 + maxanger * 0.045 + k * 0.003;
  if random() < p then
    tid := null;
    if maxanger > 0 and random() < 0.6 then
      select key::bigint into tid from jsonb_each_text(c.anger) order by value::numeric desc limit 1;
    end if;
    if tid is null then
      select id into tid from game.cults
      where season_id = c.season_id and status = 'active' and id <> cid and joined_day + 3 <= k
      order by random() limit 1;
    end if;
    select * into tg from game.cults where id = tid and status = 'active' and joined_day + 3 <= k for update;
    if found then
      if random() < 0.55 then
        if tg.shield then
          ev := game.pick(game.evd());
          update game.cults set shield = false where id = tg.id;
          insert into game.evidence(owner_id, target_id, type) values (tg.id, cid, ev);
          perform game.log(tg.id, k, 'hit', c.name || '의 위장 신도를 이중 스파이로 역이용! ‘' || ev || '’ 확보');
        elsif random() < 0.07 * game.sec(tg) then
          perform game.log(tg.id, k, 'hit', c.name || '의 폭로 시도를 보안팀이 막았다');
        else
          v := round(game.rnd(3, 7) * case when tg.sus >= 60 then 1.5 else 1 end
                                   * case when game.fol(tg.id, 7) >= 50 then 1.2 else 1 end);
          update game.cults set sus = case when sue_days > 0 then sus else least(100, sus + v) end where id = tg.id;
          perform game.news(c.season_id, k, tg.id, '[단독] ‘' || tg.name || '’ ' || game.pick(game.evd()) || ' 입수… 교주 “합성”',
            array[c.name || ' 쪽에서 흘린 거라던데', game.pick(game.cmts())]);
          perform game.log(tg.id, k, 'hit', c.name || '의 폭로: 의심도 +' || v);
          insert into game.attacks(season_id, attacker_id, target_id, kind, day, result)
          values (c.season_id, cid, tg.id, 'leak', k, jsonb_build_object('sus', v));
        end if;
      else
        select d into dd from game.district_influence where cult_id = tg.id
        order by followers * case when game.fol(cid, d) > 0 then 1.5 else 1 end desc limit 1;
        if found then
          ttot := game.tot(tg.id);
          rate := game.clamp((72 - tg.faith) / 250 + 0.02, 0.01, 0.15);
          n := least(round(game.fol(tg.id, dd) * rate * game.rnd(0.7, 1.2)), round(ttot * 0.15))::int;
          if n > 0 then
            perform game.addfol(tg.id, dd, -n); perform game.addfol(cid, dd, n);
            update game.cults set lost_total = lost_total + n where id = tg.id;
            perform game.log(tg.id, k, 'hit', c.name || '의 개종 공작: ' || game.d_name(dd) || ' 신도 ' || n || '명을 빼앗겼다');
            insert into game.attacks(season_id, attacker_id, target_id, kind, day, result)
            values (c.season_id, cid, tg.id, 'convert', k, jsonb_build_object('n', n));
          end if;
        end if;
      end if;
    end if;
  end if;
  if random() < 0.1 then
    select * into o from game.cults where season_id = c.season_id and is_npc and status = 'active' and id <> cid order by random() limit 1;
    if found then
      update game.cults set sus = least(100, sus + game.rnd(4, 9)) where id = o.id;
      perform game.news(c.season_id, k, null, '‘' || c.name || '’ vs ‘' || o.name || '’ 폭로전… “저쪽이 진짜 사이비”',
        array['둘 다 같은 거 아님?','팝콘 각'], null, true);
    end if;
  end if;
  perform game.save(c);
end $$;

-- ---------- 구역 정산 ----------
create or replace function game.settle(sid bigint, k int) returns void language plpgsql as $$
declare dd int; w bigint; mx int; old bigint;
begin
  for dd in 0..8 loop
    w := null; mx := 0;
    select di.cult_id, di.followers into w, mx
    from game.district_influence di join game.cults c on c.id = di.cult_id
    where c.season_id = sid and c.status = 'active' and di.d = dd
    order by di.followers desc, random() limit 1;
    if w is null or mx < 20 then w := null; end if;
    select rep_cult_id into old from game.districts where season_id = sid and d = dd;
    insert into game.districts(season_id, d, rep_cult_id) values (sid, dd, w)
    on conflict (season_id, d) do update set rep_cult_id = excluded.rep_cult_id;
    if w is distinct from old then
      if w is not null then perform game.log(w, k, 'tick', game.d_name(dd) || ' 대표 교단이 되었다 (포교·헌금 +20%)'); end if;
      if old is not null then perform game.log(old, k, 'tick', game.d_name(dd) || ' 대표 자리를 빼앗겼다'); end if;
    end if;
  end loop;
end $$;

-- ---------- 시즌 종료: 신명시 합동 수사 ----------
create or replace function game.end_season(sid bigint) returns void language plpgsql as $$
declare c game.cults; p numeric; worth numeric; top bigint; tname text;
begin
  select c2.id into top from game.cults c2
  where c2.season_id = sid and c2.status = 'active' order by game.inf(c2) desc limit 1;
  for c in select * from game.cults where season_id = sid and status in ('active','arrested') order by id for update loop
    if c.status = 'arrested' then
      c.ending := 'arrest'; worth := (c.money + c.offshore) * 0.3;
    elsif c.flee and c.offshore >= 1e8 then
      c.ending := 'flee'; worth := c.offshore;
    else
      p := case when c.sus < 50 then 0 else (c.sus - 50) * 2 end;
      if random() * 100 < p then c.ending := 'arrest'; worth := (c.money + c.offshore) * 0.3;
      else c.ending := case when c.id = top then 'king' else 'survive' end; worth := c.money + c.offshore; end if;
    end if;
    c.score := round(worth + game.inf(c) * 1e4);
    c.status := 'ended';
    perform game.save(c);
    if not c.is_npc then
      perform game.log(c.id, game.total_days(sid), 'tick', '신명시 합동 수사가 끝났다');
    end if;
  end loop;
  select name into tname from game.cults where id = top and ending = 'king';
  if tname is not null then
    perform game.news(sid, game.total_days(sid), top, '‘' || tname || '’ 교주, 합동 수사 피하고 신명시 1위… “대교주” 등극');
  else
    perform game.news(sid, game.total_days(sid), null, '신명시 합동 수사 종료… 1위 교단 교주는 포토라인에');
  end if;
  insert into game.hall_of_fame(season_id, user_id, nickname, cult_name, ending, score)
  select c2.season_id, c2.user_id, coalesce(pl.nickname, c2.leader), c2.name, c2.ending, c2.score
  from game.cults c2 left join game.players pl on pl.user_id = c2.user_id
  where c2.season_id = sid and not c2.is_npc;
  update game.seasons set status = 'ended' where id = sid;
end $$;

-- ---------- 시간 진행 (cron 또는 아무 요청이든 먼저 온 쪽이 처리) ----------
create or replace function game.advance(sid bigint) returns void language plpgsql as $$
declare s game.seasons; target int; r record;
begin
  select * into s from game.seasons where id = sid;
  if not found or s.status <> 'active' then return; end if;
  target := least(s.total_days, greatest(0, floor(extract(epoch from now() - s.start_at) / 3600 / s.day_hours))::int);
  if s.cur_day >= target then return; end if;
  select * into s from game.seasons where id = sid for update;
  if s.status <> 'active' then return; end if;
  while s.cur_day < target loop
    s.cur_day := s.cur_day + 1;
    for r in select id, is_npc from game.cults where season_id = sid and status = 'active' order by random() loop
      if r.is_npc then perform game.tick_npc(r.id, s.cur_day);
      else perform game.tick_player(r.id, s.cur_day, s.total_days); end if;
    end loop;
    perform game.settle(sid, s.cur_day);
    update game.seasons set cur_day = s.cur_day where id = sid;
  end loop;
  if s.cur_day >= s.total_days then perform game.end_season(sid); end if;
end $$;

create or replace function game.active_season() returns bigint language sql stable as $$
  select id from game.seasons where status = 'active' and start_at <= now() order by start_at desc limit 1
$$;

-- ---------- 시즌 만들기 (SQL Editor에서 관리자가 실행) ----------
-- 예: select game.create_season('테스트 시즌 1', 7, 6);  → 7일, 게임 하루 = 6시간 = 28일 시즌
create or replace function game.create_season(p_name text, p_days numeric default 7, p_day_hours numeric default 6,
  p_start timestamptz default now(), p_npcs int default 4) returns bigint
language plpgsql as $$
declare sid bigint; td int; i int; cid bigint;
  nn text[] := array['별빛치유원','대우주순환회','심판의시계당','행복배당협회'];
  ll text[] := array['원장 한소망','총재 마두성','당수 구종말','회장 배당금'];
  cc text[] := array['#1d9a8a','#4256d6','#8a5a2b','#e07b00'];
  aa text[] := array['h','m','f','h'];
  hh int[] := array[0,4, 5,8, 2,6, 1,3];
begin
  td := round(p_days * 24 / p_day_hours);
  insert into game.seasons(name, start_at, end_at, day_hours, total_days)
  values (p_name, p_start, p_start + make_interval(secs => td * p_day_hours * 3600), p_day_hours, td)
  returning id into sid;
  insert into game.districts(season_id, d) select sid, g from generate_series(0, 8) g;
  for i in 1..least(p_npcs, 4) loop
    insert into game.cults(season_id, is_npc, name, leader, color, npc_ax, home, money, sus, faith, fac, joined_day)
    values (sid, true, nn[i], ll[i], cc[i], aa[i], array[hh[2*i-1], hh[2*i]],
            (1 + floor(random() * 3)) * 1e7, 6 + floor(random() * 10), 50 + floor(random() * 16), 1, 1)
    returning id into cid;
    perform game.addfol(cid, hh[2*i-1], 50 + floor(random() * 60)::int);
    perform game.addfol(cid, hh[2*i], 50 + floor(random() * 60)::int);
    perform game.addfol(cid, floor(random() * 9)::int, 10 + floor(random() * 20)::int);
  end loop;
  perform game.news(sid, 1, null, '신명시에 교단 창립 붐… 시청 “종교의 자유라 막을 방법 없어”',
    array['우리 동네 상가 2층마다 하나씩 생김','종교는 세금도 안 낸다더라'], null, true);
  return sid;
end $$;
