-- 로컬 스모크 테스트: 시즌 생성 → 가입 → 행동 → 시간 강제 진행 → 시즌 종료
\set ON_ERROR_STOP 1
insert into auth.users values ('00000000-0000-0000-0000-000000000001'),('00000000-0000-0000-0000-000000000002'),('00000000-0000-0000-0000-000000000003');
select game.create_season('테스트', 7, 6, now() - interval '1 minute');

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.kt_join('박교주', 'mlm', array[0,2,0]);
select public.kt_recruit(2, 'street'), public.kt_recruit(0, 'sns'), public.kt_worship('s');
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
select public.kt_join('김교주', 'ins', array[4,4,4]);
select public.kt_recruit(1, 'street');
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.kt_join('이교주', 'pol', array[2,3,1]);

-- 하루씩 강제로 진행하며 매일 행동
do $$
declare i int; u text; st jsonb; me jsonb; ev jsonb; tgt bigint; e jsonb; d int; chs text[] := array['street','sns','camp','ref','club'];
begin
  for i in 1..30 loop
    update game.seasons set start_at = start_at - interval '6 hours', end_at = end_at - interval '6 hours';
    foreach u in array array['00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000003'] loop
      perform set_config('request.jwt.claim.sub', u, true);
      st := public.kt_state();
      me := st->'me';
      exit when (st->'season'->>'status') = 'ended';
      continue when me is null or me->>'status' <> 'active';
      for ev in select * from jsonb_array_elements(me->'events') loop
        begin perform public.kt_event((ev->>'id')::bigint, 1); exception when others then raise notice 'event: %', sqlerrm; end;
      end loop;
      begin perform public.kt_facility(); exception when others then null; end;
      begin perform public.kt_buy('water'); exception when others then null; end;
      begin perform public.kt_buy('cafe'); exception when others then null; end;
      if (me->>'sus')::numeric > 45 then begin perform public.kt_crisis('don1'); exception when others then null; end; end if;
      for e in select * from jsonb_array_elements(me->'evidence') loop
        begin perform public.kt_leak((e->>'id')::bigint, 'press'); exception when others then raise notice 'leak: %', sqlerrm; end;
      end loop;
      select (x->>'id')::bigint into tgt from jsonb_array_elements(st->'cults') x where (x->>'id')::bigint <> (me->>'id')::bigint and x->>'status'='active' order by random() limit 1;
      begin perform public.kt_spy(tgt); exception when others then raise notice 'spy: %', sqlerrm; end;
      begin perform public.kt_worship('s'); exception when others then null; end;
      for d in 1..4 loop
        begin perform public.kt_recruit(floor(random()*9)::int, chs[1+floor(random()*5)::int]); exception when others then raise notice 'recruit: %', sqlerrm; end;
      end loop;
    end loop;
  end loop;
end $$;

select id, name, is_npc, status, ending, round(score) score, round(money) money, round(sus) sus, game.tot(id) tot, fac from game.cults order by score desc nulls last;
select status, cur_day, total_days from game.seasons;
select count(*) news from game.news_items;
select kind, count(*) from game.attacks group by kind;
select text from game.actions_log where cult_id = (select id from game.cults where user_id='00000000-0000-0000-0000-000000000001') order by id desc limit 12;
select * from game.hall_of_fame;
