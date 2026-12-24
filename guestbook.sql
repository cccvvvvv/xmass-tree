-- Supabase > SQL Editor 에 붙여넣고 Run
create table if not exists public.guestbook (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(btrim(name)) between 1 and 20),
  message    text not null check (char_length(btrim(message)) between 1 and 200),
  created_at timestamptz not null default now()
);

alter table public.guestbook enable row level security;

-- 누구나 읽기
create policy "guestbook read" on public.guestbook
  for select to anon, authenticated using (true);

-- 누구나 쓰기 (이름/메시지 길이만 허용, created_at·id는 서버가 채움)
create policy "guestbook insert" on public.guestbook
  for insert to anon, authenticated
  with check (char_length(btrim(name)) between 1 and 20
          and char_length(btrim(message)) between 1 and 200);

-- 수정/삭제 정책은 만들지 않음 → 방문자는 수정·삭제 불가 (관리는 Table Editor에서)
grant select, insert on public.guestbook to anon, authenticated;

-- 스팸 완화: 전체 기준 10초에 1건 이상 들어오면 거부
create or replace function public.guestbook_throttle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.guestbook where created_at > now() - interval '10 seconds') then
    raise exception 'too many posts, try again shortly';
  end if;
  return new;
end $$;

drop trigger if exists guestbook_throttle on public.guestbook;
create trigger guestbook_throttle before insert on public.guestbook
  for each row execute function public.guestbook_throttle();
