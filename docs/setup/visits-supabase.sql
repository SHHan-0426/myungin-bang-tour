-- 방문(접속) 통계 — Supabase 테이블 + RLS + 집계 함수
-- (기존 Supabase 프로젝트에 추가해도 안전하도록 mb_ 접두사로 이름 격리)
-- 사용법: Supabase 대시보드 → 왼쪽 "SQL Editor" → New query → 아래 전체 붙여넣고 Run
--
-- 개인정보는 저장하지 않습니다:
--   - visitor/session = 브라우저가 만든 임의 난수 ID(이름·IP·연락처 아님)
--   - ref = 유입 사이트의 호스트명만(예: cafe.daum.net) — 전체 URL 아님
-- 원시 방문 기록(mb_visits)은 anon이 읽을 수 없고, 통계는 집계 함수로만 조회합니다.

create table if not exists public.mb_visits (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  day         date not null default ((now() at time zone 'Asia/Seoul')::date),
  path        text,
  visitor     text,   -- 브라우저 임의 ID(순방문자 추정)
  session     text,   -- 세션 임의 ID
  ref         text    -- 유입 호스트명만
);

create index if not exists mb_visits_day_idx on public.mb_visits (day);
create index if not exists mb_visits_visitor_idx on public.mb_visits (visitor);

-- Row Level Security 켜기
alter table public.mb_visits enable row level security;

-- 누구나(anon) 기록(insert)만 허용. 읽기/수정/삭제는 불가(운영자만 대시보드에서).
drop policy if exists "mb_visits insert" on public.mb_visits;
create policy "mb_visits insert"
  on public.mb_visits for insert
  to anon
  with check (
    (path    is null or char_length(path)    <= 200)
    and (visitor is null or char_length(visitor) <= 64)
    and (session is null or char_length(session) <= 64)
    and (ref     is null or char_length(ref)     <= 120)
  );

-- 집계만 돌려주는 함수(원시 행은 노출 안 됨). anon이 실행만 할 수 있게 권한 부여.
create or replace function public.mb_visit_stats()
returns json
language sql
security definer
set search_path = public
as $$
  select json_build_object(
    'since',         (select min(day) from mb_visits),
    'total',         (select count(*) from mb_visits),
    'uniques',       (select count(distinct visitor) from mb_visits),
    'today',         (select count(*) from mb_visits
                        where day = (now() at time zone 'Asia/Seoul')::date),
    'today_uniques', (select count(distinct visitor) from mb_visits
                        where day = (now() at time zone 'Asia/Seoul')::date),
    'week',          (select count(*) from mb_visits
                        where day >= (now() at time zone 'Asia/Seoul')::date - 6),
    'week_uniques',  (select count(distinct visitor) from mb_visits
                        where day >= (now() at time zone 'Asia/Seoul')::date - 6),
    'daily', (
      select coalesce(json_agg(r order by r.day desc), '[]'::json) from (
        select day,
               count(*)                 as views,
               count(distinct visitor)  as uniques
        from mb_visits
        where day >= (now() at time zone 'Asia/Seoul')::date - 29
        group by day
      ) r
    ),
    'paths', (
      select coalesce(json_agg(r order by r.views desc), '[]'::json) from (
        select coalesce(nullif(path,''), '(기타)') as path,
               count(*) as views
        from mb_visits
        group by 1
        order by 2 desc
        limit 20
      ) r
    ),
    'refs', (
      select coalesce(json_agg(r order by r.views desc), '[]'::json) from (
        select coalesce(nullif(ref,''), '(직접·북마크)') as ref,
               count(*) as views
        from mb_visits
        group by 1
        order by 2 desc
        limit 12
      ) r
    )
  );
$$;

grant execute on function public.mb_visit_stats() to anon;

-- 운영자 참고:
--   통계 화면: 사이트/stats.html (메뉴에 노출되지 않는 비공개 페이지, 접속키 필요)
--   원시 기록은 대시보드 Table editor(mb_visits)에서만 열람·정리 가능.
