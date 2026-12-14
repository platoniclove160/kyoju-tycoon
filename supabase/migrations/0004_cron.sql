-- 교주 타이쿤 MVP: 예약 작업
-- 5분마다 시간이 된 '하루 마감'(헌금·이탈·라이벌·구역 정산)과 시즌 종료를 처리한다.
-- pg_cron을 못 쓰는 환경이라도, 누군가 접속하면 kt_state가 같은 처리를 대신한다.

create or replace function game.cron_tick() returns void language plpgsql as $$
declare r record;
begin
  for r in select id from game.seasons where status = 'active' and start_at <= now() loop
    perform game.advance(r.id);
  end loop;
end $$;

do $$
begin
  begin
    create extension if not exists pg_cron with schema pg_catalog;
  exception when others then
    begin
      create extension if not exists pg_cron;
    exception when others then
      raise notice 'pg_cron을 켤 수 없다 (%). 접속 시 처리 방식으로만 동작한다.', sqlerrm;
      return;
    end;
  end;
  begin
    perform cron.unschedule('kyoju-tick');
  exception when others then null;
  end;
  perform cron.schedule('kyoju-tick', '*/5 * * * *', 'select game.cron_tick()');
exception when others then
  raise notice 'cron 예약 실패: %', sqlerrm;
end $$;
