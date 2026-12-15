-- game 스키마 함수의 search_path 고정 (Supabase 보안 권고 반영)
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'game' loop
    execute 'alter function ' || f || ' set search_path = pg_catalog, public';
  end loop;
end $$;
