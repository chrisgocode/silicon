-- One entry for each player with a confirmed upload. `score` sorts like the Operations: five places for the number of digits, then the first 15 digits.
-- `held` is 0, or the time until which the entry waits. Only entries that are neither hidden nor held are in the list.
-- @spec RANK-PLACE-001
create table standing (
  player text primary key, score text not null default '', stage text not null default 'transistor', step integer not null default 1, name text not null, portrait integer not null default 0,
  hidden integer not null default 0, since integer not null, held integer not null default 0
) strict, without rowid;
create index standing_order on standing(score, player) where hidden = 0 and held = 0;
-- The last pass over the list: how many are in it, and marks with their exact places, highest first.
create table ladder (id integer primary key check (id = 1), at integer not null, players integer not null, marks text not null) strict;
