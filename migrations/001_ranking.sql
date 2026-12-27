create table players (
  id uuid primary key,
  nickname text not null,
  -- Normalized nickname, so names that look the same cannot both exist.
  nickname_key text not null unique,
  -- SHA-256 of the recovery code. The code itself is never stored.
  code_hash text not null unique,
  unlocked_level integer not null default 1,
  top_level integer not null default 0,
  total_seconds integer not null default 0,
  ranked_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index players_ranking on players (top_level desc, total_seconds, ranked_at, id);
create index players_created_at on players (created_at);

create table level_records (
  player_id uuid not null references players (id) on delete cascade,
  level integer not null,
  best_seconds integer not null,
  updated_at timestamptz not null default now(),
  primary key (player_id, level)
);
