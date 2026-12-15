# 교주 타이쿤 (MVP)

신명시 9개 구역을 두고 교단끼리 경쟁하는 블랙코미디 경영 시뮬레이션. 비동기 PvP, 시즌제.

- `prototype/index.html`: 1단계 싱글플레이 프로토타입 (파일 하나, 브라우저 저장)
- 이 저장소의 Next.js 앱: 2단계 MVP (계정, 서버 계산, 구역 점령, 폭로전, 뉴스 피드)

## 구조

| 경로 | 내용 |
|---|---|
| `app/`, `components/`, `lib/` | Next.js 15 클라이언트 (UI만 담당) |
| `supabase/migrations/0001~0005` | 테이블, 게임 로직, API 함수, 자동 마감(pg_cron), 보안 설정 |
| `supabase/setup.sql` | 위 5개 파일을 하나로 합친 것 (SQL Editor에 붙여넣기용) |
| `supabase/test/` | 로컬 테스트 전용 (실서버에 실행하지 말 것) |

게임 계산은 모두 DB 함수에서 일어납니다. 테이블은 `game` 스키마에 있어 API로 직접 읽거나 쓸 수 없고,
브라우저는 로그인한 사용자만 `public.kt_*` 함수를 호출할 수 있습니다. 하루 마감은 요청이 들어올 때
자동 처리되고, pg_cron이 켜져 있으면 5분마다 한 번 더 확인합니다.

## 설정 순서

1. **DB 만들기**: Supabase 대시보드 → SQL Editor → `supabase/setup.sql` 전체를 붙여넣고 Run.
2. **시즌 만들기**: SQL Editor에서
   ```sql
   select game.create_season('지인 테스트 시즌 1', 7, 6);
   ```
   (7일 시즌, 게임 하루 = 6시간 → 총 28일차, NPC 교단 4개)
3. **자동 마감(선택)**: Database → Extensions에서 `pg_cron`을 켠 뒤 `supabase/migrations/0004_cron.sql`만 다시 실행.
   켜지 않아도 누군가 접속할 때마다 밀린 날짜가 처리됩니다.
4. **로그인 설정**: Authentication → URL Configuration
   - Site URL: 배포 주소 (예: `https://kyoju-tycoon.vercel.app`)
   - Redirect URLs: 배포 주소와 `http://localhost:3000`
   - Authentication → Providers에서 Email이 켜져 있는지 확인 (매직링크)
5. **배포(Vercel)**: 저장소 Import → Environment Variables에
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY` (Project Settings → API의 anon/publishable 키)

   **service_role 키나 DB 비밀번호는 절대 넣지 마세요.**

## 로컬 실행

```bash
cp .env.example .env.local   # 값 채우기
npm install
npm run dev
```

## 운영 팁

- 새 시즌: 이전 시즌이 끝난 뒤 `select game.create_season('시즌 2', 28, 24);` (28일, 하루=24시간)
- 시즌을 강제로 끝내기: `update game.seasons set end_at = now() where status = 'active';` 후 아무나 접속
- 기본 무료 플랜의 매직링크 메일은 시간당 발송 수가 적습니다. 지인이 많으면 Authentication → SMTP에 메일 서비스를 연결하세요.

## 로드맵

- 3단계: 개종 작전, 토론회, 엔딩 연출 강화
- 4단계: 집회, 동맹
