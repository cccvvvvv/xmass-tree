-- Live chat for xmass-tree  ·  Supabase > SQL Editor 에 붙여넣고 Run
-- (여러 번 실행해도 안전하게 작성됨)

create table if not exists public.chat (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(btrim(name)) between 1 and 20),
  message    text not null check (char_len-- =====================================================================
-- xmass-tree · Supabase 전체 설정 (방명록 · 채팅 · 차단 · 쓰기 제한 · 접속자 수)
-- Supabase > SQL Editor 에 통째로 붙여넣고 Run
-- 처음 설치 / 일부만 설치된 상태 모두 OK. 여러 번 실행해도 안전하고 기존 글은 유지됩니다.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1) 테이블
-- ---------------------------------------------------------------------
create table if not exists public.guestbook (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(btrim(name)) between 1 and 20),
  message    text not null check (char_length(btrim(message)) between 1 and 200),
  created_at timestamptz not null default now()
);

create table if not exists public.chat (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(btrim(name)) between 1 and 20),
  message    text not null check (char_length(btrim(message)) between 1 and 100
                                  and message !~* '(https?://|www\.)'),      -- 링크 금지
  created_at timestamptz not null default now()
);

-- 작성자 브라우저 ID (차단용)
alter table public.guestbook add column if not exists client_id text;
alter table public.chat      add column if not exists client_id text;

create index if not exists guestbook_created_idx on public.guestbook (created_at desc);
create index if not exists guestbook_client_idx  on public.guestbook (client_id, created_at desc);
create index if not exists chat_created_at_idx   on public.chat (created_at desc);
create index if not exists chat_client_idx       on public.chat (client_id, created_at desc);

-- 차단 목록 / 접속자 (방문자는 직접 접근 불가)
create table if not exists public.banned (
  client_id  text primary key,
  reason     text,
  created_at timestamptz not null default now()
);
create table if not exists public.visitors (
  client_id text primary key,
  seen_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 2) 권한: 방문자는 읽기(client_id 제외) + 쓰기만. 수정/삭제 불가
-- ---------------------------------------------------------------------
alter table public.guestbook enable row level security;
alter table public.chat      enable row level security;
alter table public.banned    enable row level security;
alter table public.visitors  enable row level security;

revoke all on public.guestbook, public.chat, public.banned, public.visitors from anon, authenticated;
grant select (id, name, message, created_at) on public.guestbook, public.chat to anon, authenticated;
grant insert (name, message, client_id)      on public.guestbook, public.chat to anon, authenticated;

create or replace function public.is_banned(cid text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.banned where client_id = cid)
$$;
grant execute on function public.is_banned(text) to anon, authenticated;

drop policy if exists "guestbook read"   on public.guestbook;
drop policy if exists "guestbook insert" on public.guestbook;
create policy "guestbook read" on public.guestbook for select to anon, authenticated using (true);
create policy "guestbook insert" on public.guestbook for insert to anon, authenticated
  with check (char_length(btrim(name)) between 1 and 20
              and char_length(btrim(message)) between 1 and 200
              and client_id is not null and char_length(client_id) between 6 and 40
              and not public.is_banned(client_id));

drop policy if exists "chat read"   on public.chat;
drop policy if exists "chat insert" on public.chat;
create policy "chat read" on public.chat for select to anon, authenticated using (true);
create policy "chat insert" on public.chat for insert to anon, authenticated
  with check (client_id is not null and char_length(client_id) between 6 and 40
              and not public.is_banned(client_id));

-- ---------------------------------------------------------------------
-- 3) 도배 방지 (한 사람당 + 사이트 전체 안전장치)
-- ---------------------------------------------------------------------
create or replace function public.guestbook_throttle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.guestbook                       -- 한 사람당 30초에 1개
             where client_id = new.client_id and created_at > now() - interval '30 seconds') then
    raise exception 'slow down';
  end if;
  if (select count(*) from public.guestbook                         -- 사이트 전체 1분에 30개
      where created_at > now() - interval '60 seconds') >= 30 then
    raise exception 'guestbook is busy';
  end if;
  return new;
end $$;
drop trigger if exists guestbook_throttle on public.guestbook;
create trigger guestbook_throttle before insert on public.guestbook
  for each row execute function public.guestbook_throttle();

create or replace function public.chat_throttle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.chat                            -- 한 사람당 1초에 1개
             where client_id = new.client_id and created_at > now() - interval '1 second') then
    raise exception 'slow down';
  end if;
  if (select count(*) from public.chat                              -- 사이트 전체 10초에 10개
      where created_at > now() - interval '10 seconds') >= 10 then
    raise exception 'chat is busy';
  end if;
  return new;
end $$;
drop trigger if exists chat_throttle on public.chat;
create trigger chat_throttle before insert on public.chat
  for each row execute function public.chat_throttle();

-- ---------------------------------------------------------------------
-- 4) 실시간 채팅 (Realtime)
-- ---------------------------------------------------------------------
do $$ begin
  alter publication supabase_realtime add table public.chat;
exception when duplicate_object then null;
end $$;

-- ---------------------------------------------------------------------
-- 5) 접속자 수 (index.html 의 HEARTBEAT_SEC / ONLINE_WINDOW_SEC 로 조절)
-- ---------------------------------------------------------------------
drop function if exists public.heartbeat(text);
create or replace function public.heartbeat(cid text, win integer default 15) returns integer
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if cid is null or char_length(cid) not between 6 and 40 then return 0; end if;
  win := least(greatest(coalesce(win, 15), 5), 600);
  insert into public.visitors (client_id, seen_at) values (cid, now())
    on conflict (client_id) do update set seen_at = now();
  delete from public.visitors where seen_at < now() - interval '10 minutes';
  select count(*) into n from public.visitors where seen_at > now() - make_interval(secs => win);
  return n;
end $$;
grant execute on function public.heartbeat(text, integer) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 6) 운영자 전용 차단 함수 (SQL Editor 에서만 실행 가능)
--    select ban_chat(123);  select ban_guestbook(45);  select unban('ID');  select unban_all();
-- ---------------------------------------------------------------------
create or replace function public.ban_chat(msg_id bigint, why text default null) returns text
language plpgsql security definer set search_path = public as $$
declare cid text;
begin
  select client_id into cid from public.chat where id = msg_id;
  if cid is null then return 'chat #' || msg_id || ': 브라우저 ID 없음'; end if;
  insert into public.banned (client_id, reason) values (cid, why) on conflict do nothing;
  delete from public.chat where client_id = cid;
  delete from public.guestbook where client_id = cid;
  return 'banned ' || cid;
end $$;

create or replace function public.ban_guestbook(msg_id bigint, why text default null) returns text
language plpgsql security definer set search_path = public as $$
declare cid text;
begin
  select client_id into cid from public.guestbook where id = msg_id;
  if cid is null then return 'guestbook #' || msg_id || ': 브라우저 ID 없음'; end if;
  insert into public.banned (client_id, reason) values (cid, why) on conflict do nothing;
  delete from public.chat where client_id = cid;
  delete from public.guestbook where client_id = cid;
  return 'banned ' || cid;
end $$;

create or replace function public.unban(cid text) returns text
language sql security definer set search_path = public as $$
  delete from public.banned where client_id = cid returning 'unbanned ' || cid
$$;

create or replace function public.unban_all() returns text
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from public.banned; get diagnostics n = row_count;
  return 'unbanned ' || n;
end $$;

revoke execute on function public.ban_chat(bigint, text), public.ban_guestbook(bigint, text),
                           public.unban(text), public.unban_all() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 7) 확인: 아래 결과가 모두 true 면 설치 완료
-- ---------------------------------------------------------------------
select
  exists (select 1 from information_schema.columns where table_name = 'chat' and column_name = 'client_id')      as chat_ready,
  exists (select 1 from information_schema.columns where table_name = 'guestbook' and column_name = 'client_id') as guestbook_ready,
  exists (select 1 from pg_proc where proname = 'heartbeat' and pronargs = 2)                                    as online_counter_ready,
  exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'chat')         as realtime_ready;gth(btrim(message)) between 1 and 100
                                  and message !~* '(https?://|www\.)'),      -- 링크 금지
  created_at timestamptz not null default now()
);
create index if not exists chat_created_at_idx on public.chat (created_at desc);

alter table public.chat enable row level security;

drop policy if exists "chat read" on public.chat;
create policy "chat read" on public.chat for select to anon, authenticated using (true);

drop policy if exists "chat insert" on public.chat;
create policy "chat insert" on public.chat for insert to anon, authenticated with check (true);

grant select, insert on public.chat to anon, authenticated;   -- 수정/삭제는 불가

-- 도배 방지: 사이트 전체 기준 10초에 15개까지
create or replace function public.chat_throttle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.chat where created_at > now() - interval '10 seconds') >= 15 then
    raise exception 'chat is busy, slow down';
  end if;
  return new;
end $$;
drop trigger if exists chat_throttle on public.chat;
create trigger chat_throttle before insert on public.chat
  for each row execute function public.chat_throttle();

-- 실시간 전송 켜기 (Realtime)
do $$ begin
  alter publication supabase_realtime add table public.chat;
exception when duplicate_object then null;
end $$;
