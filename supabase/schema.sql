-- Вангую! — база для Supabase.
-- Как запустить: Supabase → SQL Editor → New query → вставить весь файл → Run.
-- В конце скрипт покажет личные ссылки игроков. Их нужно разослать каждому лично.
-- Скрипт можно запускать повторно: данные не сотрутся, функции обновятся.

-- ───────────── Таблицы ─────────────
create table if not exists players(
  id         text primary key,
  name       text not null,
  color      text not null,
  initials   text not null,
  token      text not null unique default replace(gen_random_uuid()::text, '-', ''),
  is_admin   boolean not null default false,
  balance    int not null default 1000,
  bonus_week date not null default (date_trunc('week', now() at time zone 'Europe/Moscow'))::date,
  created_at timestamptz not null default now()
);

create table if not exists questions(
  id          bigint generated always as identity primary key,
  title       text not null check (char_length(title) between 3 and 120),
  qtype       text not null check (qtype in ('date','yesno','option','number')),
  options     text[],
  unit        text,
  author      text not null references players(id),
  deadline    timestamptz not null,
  color       text not null default '#ff2e93',
  emoji       text not null default '🔮',
  show_bets   boolean not null default false,
  result      text,
  resolved_at timestamptz,
  refund      boolean,
  created_at  timestamptz not null default now()
);

create table if not exists bets(
  question_id bigint not null references questions(id) on delete cascade,
  player_id   text not null references players(id),
  value       text not null,
  stake       int not null check (stake >= 10),
  all_in      boolean not null default false,
  payout      int,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  primary key (question_id, player_id)
);

create table if not exists comments(
  id          bigint generated always as identity primary key,
  question_id bigint not null references questions(id) on delete cascade,
  player_id   text not null references players(id),
  body        text not null check (char_length(body) between 1 and 300),
  created_at  timestamptz not null default now()
);

create table if not exists reactions(
  comment_id bigint not null references comments(id) on delete cascade,
  player_id  text not null references players(id),
  emoji      text not null check (emoji in ('👏','🤡','🔥','😂')),
  primary key (comment_id, player_id, emoji)
);

-- Участников можно добавлять и отключать с сайта (функции admin_*).
alter table players add column if not exists active boolean not null default true;
alter table players add column if not exists avatar text;
do $$ begin
  alter table players add constraint players_avatar_check
    check (avatar is null or (length(avatar) < 120000 and avatar like 'data:image/%'));
exception when duplicate_object then null; end $$;

-- Прямого доступа к таблицам у сайта нет: всё идёт через функции ниже,
-- каждая проверяет личный токен игрока.
alter table players   enable row level security;
alter table questions enable row level security;
alter table bets      enable row level security;
alter table comments  enable row level security;
alter table reactions enable row level security;
revoke all on players, questions, bets, comments, reactions from anon, authenticated;

-- ───────────── Внутренние функции ─────────────
-- Жалованье: +100 фишек каждому за каждый наступивший понедельник (по Москве).
create or replace function _bonus() returns void
language plpgsql security definer set search_path = public as $$
declare cur date := (date_trunc('week', now() at time zone 'Europe/Moscow'))::date;
begin
  update players set balance = balance + 100 * ((cur - bonus_week) / 7), bonus_week = cur
  where bonus_week < cur and active;
end $$;

create or replace function _me(p_token text) returns players
language plpgsql security definer set search_path = public as $$
declare r players;
begin
  select * into r from players where token = p_token and active;
  if not found then raise exception 'bad_token'; end if;
  return r;
end $$;

create or replace function _valid(q questions, v text) returns boolean
language plpgsql immutable as $$
begin
  if v is null or v = '' then return false; end if;
  case q.qtype
    when 'date'   then return v ~ '^\d{4}-\d{2}-\d{2}$' and v::date is not null;
    when 'yesno'  then return v in ('yes','no');
    when 'option' then return v = any(q.options);
    when 'number' then return v ~ '^-?\d+(\.\d+)?$';
  end case;
  return false;
exception when others then return false;
end $$;

-- Делит банк. Перед пересчётом отменяет прошлую раздачу (если итог исправляют).
create or replace function _settle(p_qid bigint) returns void
language plpgsql security definer set search_path = public as $$
declare q questions; pot int; wsum int; best numeric; rest int; top text;
begin
  select * into q from questions where id = p_qid;
  update players p set balance = p.balance - b.payout
    from bets b where b.question_id = p_qid and b.player_id = p.id and b.payout is not null;
  update bets set payout = 0 where question_id = p_qid;

  select coalesce(sum(stake), 0) into pot from bets where question_id = p_qid;

  create temp table if not exists _w(player_id text, stake int, dist numeric) on commit drop;
  truncate _w;
  insert into _w
    select player_id, stake,
      case q.qtype
        when 'date'   then abs(value::date - q.result::date)
        when 'number' then abs(value::numeric - q.result::numeric)
        else case when value = q.result then 0 else null end
      end
    from bets where question_id = p_qid;

  select min(dist) into best from _w;
  delete from _w where dist is distinct from best or best is null;
  select coalesce(sum(stake), 0) into wsum from _w;

  if wsum = 0 then
    update bets set payout = stake where question_id = p_qid;
    update questions set refund = true where id = p_qid;
  else
    update bets b set payout = floor(pot::numeric * w.stake / wsum)
      from _w w where b.question_id = p_qid and b.player_id = w.player_id;
    select pot - coalesce(sum(payout), 0) into rest from bets where question_id = p_qid;
    select w.player_id into top from _w w join bets b on b.question_id = p_qid and b.player_id = w.player_id
      order by w.stake desc, b.created_at limit 1;
    update bets set payout = payout + rest where question_id = p_qid and player_id = top;
    update questions set refund = false where id = p_qid;
  end if;

  update players p set balance = p.balance + b.payout
    from bets b where b.question_id = p_qid and b.player_id = p.id;
end $$;

-- ───────────── Функции для сайта ─────────────
create or replace function get_state(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  perform _bonus();
  me := _me(p_token);
  return jsonb_build_object(
    'now', now(),
    'me', me.id,
    'players', (select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'color', color,
        'initials', initials, 'balance', balance, 'is_admin', is_admin, 'active', active, 'avatar', avatar) order by created_at, id) from players),
    'questions', coalesce((select jsonb_agg(x.j order by x.created_at desc) from (
      select q.created_at, jsonb_build_object(
        'id', q.id, 'title', q.title, 'type', q.qtype, 'options', q.options, 'unit', q.unit,
        'author', q.author, 'deadline', q.deadline, 'color', q.color, 'emoji', q.emoji,
        'show_bets', q.show_bets, 'result', q.result, 'resolved_at', q.resolved_at,
        'refund', q.refund, 'created_at', q.created_at,
        'n', (select count(*) from bets where question_id = q.id),
        'pot', (select coalesce(sum(stake), 0) from bets where question_id = q.id),
        'bets', coalesce((select jsonb_agg(jsonb_build_object('player', b.player_id, 'value', b.value,
            'stake', b.stake, 'all_in', b.all_in, 'payout', b.payout, 'at', b.created_at) order by b.created_at)
          from bets b where b.question_id = q.id
            and (b.player_id = me.id or not (q.resolved_at is null and now() < q.deadline and not q.show_bets))), '[]'),
        'comments', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'player', c.player_id,
            'body', c.body, 'at', c.created_at,
            'reactions', coalesce((select jsonb_object_agg(r.emoji, r.ps) from
              (select emoji, jsonb_agg(player_id) ps from reactions where comment_id = c.id group by emoji) r), '{}'))
            order by c.created_at)
          from comments c where c.question_id = q.id), '[]')
      ) j from questions q) x), '[]')
  );
end $$;

create or replace function place_bet(p_token text, p_qid bigint, p_value text, p_stake int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players; q questions; old int := 0;
begin
  perform _bonus();
  me := _me(p_token);
  select * into q from questions where id = p_qid for update;
  if not found then raise exception 'no_question'; end if;
  if q.resolved_at is not null or now() >= q.deadline then raise exception 'closed'; end if;
  if not _valid(q, p_value) then raise exception 'bad_value'; end if;
  select stake into old from bets where question_id = p_qid and player_id = me.id;
  old := coalesce(old, 0);
  if p_stake is null or p_stake < 10 then raise exception 'min_stake'; end if;
  if p_stake > me.balance + old then raise exception 'no_chips'; end if;
  update players set balance = balance + old - p_stake where id = me.id;
  insert into bets(question_id, player_id, value, stake, all_in)
    values (p_qid, me.id, p_value, p_stake, p_stake = me.balance + old)
    on conflict (question_id, player_id) do update
      set value = excluded.value, stake = excluded.stake, all_in = excluded.all_in, updated_at = now();
  return get_state(p_token);
end $$;

create or replace function create_question(p_token text, p_title text, p_type text, p_options text[],
  p_unit text, p_deadline timestamptz, p_color text, p_emoji text, p_show boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players; nid bigint; opts text[];
begin
  me := _me(p_token);
  if p_deadline is null or p_deadline < now() + interval '5 minutes' then raise exception 'bad_deadline'; end if;
  if p_type = 'option' then
    select array_agg(distinct trim(o)) into opts from unnest(p_options) o where trim(o) <> '';
    if coalesce(array_length(opts, 1), 0) < 2 then raise exception 'few_options'; end if;
  end if;
  if p_color !~ '^#[0-9a-fA-F]{6}$' then p_color := '#ff2e93'; end if;
  insert into questions(title, qtype, options, unit, author, deadline, color, emoji, show_bets)
    values (trim(p_title), p_type, opts, nullif(trim(coalesce(p_unit, '')), ''), me.id, p_deadline,
            p_color, left(coalesce(nullif(p_emoji, ''), '🔮'), 8), coalesce(p_show, false))
    returning id into nid;
  return get_state(p_token) || jsonb_build_object('created', nid);
end $$;

create or replace function set_result(p_token text, p_qid bigint, p_value text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players; q questions;
begin
  me := _me(p_token);
  select * into q from questions where id = p_qid for update;
  if not found then raise exception 'no_question'; end if;
  if me.id <> q.author and not me.is_admin then raise exception 'forbidden'; end if;
  if q.resolved_at is null and now() < q.deadline then raise exception 'still_open'; end if;
  if q.resolved_at is not null and not me.is_admin then raise exception 'already'; end if;
  if not _valid(q, p_value) then raise exception 'bad_value'; end if;
  update questions set result = p_value, resolved_at = now() where id = p_qid;
  perform _settle(p_qid);
  return get_state(p_token);
end $$;

create or replace function add_comment(p_token text, p_qid bigint, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _me(p_token);
  insert into comments(question_id, player_id, body) values (p_qid, me.id, trim(p_body));
  return get_state(p_token);
end $$;

create or replace function toggle_reaction(p_token text, p_comment bigint, p_emoji text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _me(p_token);
  delete from reactions where comment_id = p_comment and player_id = me.id and emoji = p_emoji;
  if not found then
    insert into reactions(comment_id, player_id, emoji) values (p_comment, me.id, p_emoji);
  end if;
  return get_state(p_token);
end $$;

-- Удалить вопрос: автор или админ, в любой момент.
-- До итога ставки возвращаются; после итога раздача отменяется и ставки возвращаются.
create or replace function delete_question(p_token text, p_qid bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players; q questions;
begin
  me := _me(p_token);
  select * into q from questions where id = p_qid for update;
  if not found then raise exception 'no_question'; end if;
  if me.id <> q.author and not me.is_admin then raise exception 'forbidden'; end if;
  update players p set balance = p.balance + b.stake - coalesce(b.payout, 0)
    from bets b where b.question_id = p_qid and b.player_id = p.id;
  delete from questions where id = p_qid;
  return get_state(p_token);
end $$;

-- ───────────── Участники ─────────────
create or replace function _admin(p_token text) returns players
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _me(p_token);
  if not me.is_admin then raise exception 'forbidden'; end if;
  return me;
end $$;

-- Админ добавляет участника: 1000 фишек на старте, ответ содержит его личный токен.
create or replace function admin_add_player(p_token text, p_name text, p_color text, p_avatar text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare nid text; tok text;
begin
  perform _admin(p_token);
  p_name := trim(coalesce(p_name, ''));
  if char_length(p_name) not between 1 and 30 then raise exception 'bad_name'; end if;
  if exists (select 1 from players where lower(name) = lower(p_name) and active) then raise exception 'name_taken'; end if;
  if p_color !~ '^#[0-9a-fA-F]{6}$' then p_color := '#dcf54a'; end if;
  nid := 'p' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
  insert into players(id, name, color, initials, avatar)
    values (nid, p_name, p_color, upper(left(p_name, 1)), nullif(p_avatar, ''))
    returning token into tok;
  return get_state(p_token) || jsonb_build_object('invite', tok, 'player', nid);
end $$;

-- Новая личная ссылка взамен утёкшей: старая сразу перестаёт работать.
create or replace function admin_reset_link(p_token text, p_player text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare tok text; me players;
begin
  me := _admin(p_token);
  update players set token = replace(gen_random_uuid()::text, '-', '') where id = p_player returning token into tok;
  if tok is null then raise exception 'no_player'; end if;
  if p_player = me.id then return get_state(tok) || jsonb_build_object('invite', tok, 'self', true); end if;
  return get_state(p_token) || jsonb_build_object('invite', tok);
end $$;

-- Ссылки всех участников — только для админа, чтобы переслать заново.
create or replace function admin_links(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform _admin(p_token);
  return coalesce((select jsonb_object_agg(id, token) from players), '{}');
end $$;

-- Отключить или вернуть участника. История ставок остаётся.
create or replace function admin_set_active(p_token text, p_player text, p_active boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _admin(p_token);
  if p_player = me.id then raise exception 'self'; end if;
  update players set active = coalesce(p_active, true) where id = p_player;
  if not found then raise exception 'no_player'; end if;
  return get_state(p_token);
end $$;

-- Любой игрок может сменить своё фото (или убрать, передав пустую строку).
create or replace function set_avatar(p_token text, p_avatar text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _me(p_token);
  update players set avatar = nullif(p_avatar, '') where id = me.id;
  return get_state(p_token);
end $$;

-- Доступ: сайт может вызывать только функции ниже.
revoke execute on function _bonus(), _me(text), _admin(text), _valid(questions, text), _settle(bigint) from public, anon, authenticated;
revoke execute on function get_state(text), place_bet(text, bigint, text, int),
  create_question(text, text, text, text[], text, timestamptz, text, text, boolean),
  set_result(text, bigint, text), add_comment(text, bigint, text), toggle_reaction(text, bigint, text),
  admin_add_player(text, text, text, text), admin_reset_link(text, text), admin_links(text),
  admin_set_active(text, text, boolean), set_avatar(text, text), delete_question(text, bigint) from public;
grant execute on function get_state(text), place_bet(text, bigint, text, int),
  create_question(text, text, text, text[], text, timestamptz, text, text, boolean),
  set_result(text, bigint, text), add_comment(text, bigint, text), toggle_reaction(text, bigint, text),
  admin_add_player(text, text, text, text), admin_reset_link(text, text), admin_links(text),
  admin_set_active(text, text, boolean), set_avatar(text, text), delete_question(text, bigint) to anon, authenticated;

-- ───────────── Письма ─────────────
-- Почту и настройки каждый задаёт сам в «Мои прогнозы». Чужие адреса сайт никому не показывает.
alter table players add column if not exists email text;
alter table players add column if not exists notify_new boolean not null default true;
alter table players add column if not exists notify_close text not null default 'unvoted';
do $$ begin
  alter table players add constraint players_notify_close_check check (notify_close in ('always','unvoted','never'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table players add constraint players_email_check check (email is null or email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');
exception when duplicate_object then null; end $$;
-- Отметки «письмо уже ушло». Старые вопросы считаем разосланными, новые — нет.
alter table questions add column if not exists mail_new boolean not null default true;
alter table questions alter column mail_new set default false;
alter table questions add column if not exists mail_close boolean not null default true;
alter table questions alter column mail_close set default false;

-- Секрет для скрипта рассылки. Создаётся в базе случайным, сайт его не видит.
create table if not exists app_secrets(key text primary key, value text not null);
alter table app_secrets enable row level security;
revoke all on app_secrets from anon, authenticated;
insert into app_secrets(key, value) values ('mail', replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''))
  on conflict (key) do nothing;

create or replace function my_settings(p_token text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players;
begin
  me := _me(p_token);
  return jsonb_build_object('email', me.email, 'notify_new', me.notify_new, 'notify_close', me.notify_close);
end $$;

create or replace function set_notify(p_token text, p_email text, p_new boolean, p_close text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me players; e text := nullif(lower(trim(p_email)), '');
begin
  me := _me(p_token);
  if e is not null and (length(e) > 120 or e !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'bad_email'; end if;
  if p_close not in ('always','unvoted','never') then raise exception 'bad_value'; end if;
  update players set email = e, notify_new = coalesce(p_new, true), notify_close = p_close where id = me.id;
  return my_settings(p_token);
end $$;

-- Скрипт рассылки (Google Apps Script) раз в 5 минут забирает отсюда готовые к отправке письма.
-- Новый вопрос — всем, кроме автора. Напоминание — за сутки до закрытия
-- (у короткого вопроса — на середине срока; вопросам короче 2 часов напоминания нет).
create or replace function mail_pull(p_secret text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare out jsonb := '[]'; q questions; total int;
begin
  if p_secret is null or p_secret <> (select value from app_secrets where key = 'mail') then raise exception 'forbidden'; end if;
  select count(*) into total from players where active;

  for q in select * from questions where not mail_new and resolved_at is null and deadline > now() order by id for update loop
    out := out || coalesce((select jsonb_agg(jsonb_build_object('kind', 'new', 'to', p.email, 'name', p.name,
        'balance', p.balance, 'q', _mail_q(q, total), 'my_bet', null))
      from players p where p.active and p.email is not null and p.notify_new and p.id <> q.author), '[]');
    update questions set mail_new = true where id = q.id;
  end loop;

  for q in select * from questions where mail_new and not mail_close and resolved_at is null and deadline > now()
      and deadline - created_at >= interval '2 hours'
      and now() >= deadline - least(interval '24 hours', (deadline - created_at) / 2)
      order by id for update loop
    out := out || coalesce((select jsonb_agg(jsonb_build_object('kind', 'close', 'to', p.email, 'name', p.name,
        'balance', p.balance, 'q', _mail_q(q, total),
        'my_bet', (select jsonb_build_object('value', b.value, 'stake', b.stake) from bets b where b.question_id = q.id and b.player_id = p.id)))
      from players p where p.active and p.email is not null
        and (p.notify_close = 'always' or (p.notify_close = 'unvoted'
             and not exists (select 1 from bets b where b.question_id = q.id and b.player_id = p.id)))), '[]');
    update questions set mail_close = true where id = q.id;
  end loop;
  -- Вопросы, закрывшиеся без напоминания (короткие), больше не ждут его.
  update questions set mail_close = true where not mail_close and (deadline <= now() or resolved_at is not null);
  return out;
end $$;

create or replace function _mail_q(q questions, total int) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', q.id, 'title', q.title, 'type', q.qtype, 'options', q.options, 'unit', q.unit,
    'emoji', q.emoji, 'deadline', q.deadline,
    'author', (select jsonb_build_object('id', a.id, 'name', a.name, 'color', a.color, 'initials', a.initials) from players a where a.id = q.author),
    'pot', (select coalesce(sum(stake), 0) from bets where question_id = q.id),
    'voted', (select count(*) from bets where question_id = q.id),
    'total', total,
    'voters', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'color', p.color, 'initials', p.initials) order by b.created_at)
      from bets b join players p on p.id = b.player_id where b.question_id = q.id), '[]'));
$$;

revoke execute on function my_settings(text), set_notify(text, text, boolean, text), mail_pull(text), _mail_q(questions, int) from public;
grant execute on function my_settings(text), set_notify(text, text, boolean, text), mail_pull(text) to anon, authenticated;

-- ───────────── Игроки ─────────────
insert into players(id, name, color, initials, is_admin) values
  ('leonid',   'Леонид',   '#dcf54a', 'Л',   true),
  ('katerina', 'Катерина', '#dcf54a', 'К',   false),
  ('ilya',     'Илья',     '#ff9a1f', 'И',   false),
  ('lin',      'Лин',      '#ff2e93', 'Лин', false),
  ('masha',    'Маша',     '#b58cf5', 'М',   false)
on conflict (id) do nothing;

-- Личные ссылки: скопируйте и разошлите каждому лично.
-- Адрес сайта — в строке ниже.
with site(url) as (values ('https://leonidagron.github.io/Vanguyu/'))
select name as "Игрок", site.url || '?k=' || token as "Личная ссылка"
from players, site where active order by players.created_at, id;
