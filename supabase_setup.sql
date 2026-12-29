-- Run this setup in the Supabase SQL Editor to enable shared messages.

drop function if exists public.send_message(text, text, text);

do $cleanup$
begin
  if to_regclass('private.message_config') is not null then
    execute 'drop table private.message_config';
  end if;
end
$cleanup$;

create table if not exists public.messages (
  id bigint generated always as identity primary key,
  author text not null check (author in ('مازن', 'وفاء')),
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index if not exists messages_created_id_idx
  on public.messages (created_at desc, id desc);

alter table public.messages enable row level security;

drop policy if exists "Anyone can read messages" on public.messages;
create policy "Anyone can read messages"
  on public.messages
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Anyone can add messages" on public.messages;
create policy "Anyone can add messages"
  on public.messages
  for insert
  to anon, authenticated
  with check (
    author in ('مازن', 'وفاء')
    and char_length(btrim(body)) between 1 and 1000
  );

revoke all on table public.messages from anon, authenticated;
grant select on table public.messages to anon, authenticated;
grant insert (author, body) on table public.messages to anon, authenticated;
grant usage on sequence public.messages_id_seq to anon, authenticated;
