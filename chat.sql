-- Live chat for xmass-tree  ·  Supabase > SQL Editor 에 붙여넣고 Run
-- (여러 번 실행해도 안전하게 작성됨)

create table if not exists public.chat (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(btrim(name)) between 1 and 20),
  message    text not null check (char_length(btrim(message)) between 1 and 100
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
