-- Run this setup in the Supabase SQL Editor.
-- Then choose a shared passphrase of 8 to 72 UTF-8 bytes privately and run the commented
-- INSERT below after replacing its placeholder. Never commit the passphrase.

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

create schema if not exists private;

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

revoke all on table public.messages from anon, authenticated;
grant select on table public.messages to anon, authenticated;

create table if not exists private.message_config (
  singleton boolean primary key default true check (singleton),
  passcode_hash text not null
);

alter table private.message_config enable row level security;
revoke all on schema private from public, anon, authenticated;
revoke all on table private.message_config from public, anon, authenticated;

create or replace function public.send_message(
  p_author text,
  p_text text,
  p_passcode text
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  stored_hash text;
begin
  if p_author is null or p_author not in ('مازن', 'وفاء') then
    raise exception 'Invalid author' using errcode = '22023';
  end if;

  if p_text is null or char_length(btrim(p_text)) not between 1 and 1000 then
    raise exception 'Message must contain 1 to 1000 characters' using errcode = '22023';
  end if;

  if p_passcode is null
    or char_length(p_passcode) < 8
    or octet_length(p_passcode) > 72 then
    raise exception 'Invalid shared passcode' using errcode = '28000';
  end if;

  select config.passcode_hash
    into stored_hash
    from private.message_config as config
    where config.singleton = true;

  if stored_hash is null
    or extensions.crypt(p_passcode, stored_hash) is distinct from stored_hash then
    raise exception 'Invalid shared passcode' using errcode = '28000';
  end if;

  insert into public.messages (author, body)
    values (p_author, btrim(p_text));
end;
$$;

revoke all on function public.send_message(text, text, text) from public, anon, authenticated;
grant execute on function public.send_message(text, text, text) to anon, authenticated;

-- After running the setup above, replace the placeholder with your shared
-- passphrase and run this statement privately in the Supabase SQL Editor:
--
-- insert into private.message_config (singleton, passcode_hash)
-- values (
--   true,
--   extensions.crypt('REPLACE_WITH_YOUR_PRIVATE_SHARED_PASSPHRASE', extensions.gen_salt('bf', 12))
-- )
-- on conflict (singleton) do update
--   set passcode_hash = excluded.passcode_hash;
