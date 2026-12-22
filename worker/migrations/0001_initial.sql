-- Times are UTC milliseconds. Credentials, keys and Apple subjects are stored only as digests.
create table player (
  id text primary key, state text not null default 'active', created integer not null, catalog text not null,
  unregistered integer not null default 0, -- 1 until a new guest makes their first authenticated request
  generation integer not null default 1, revision integer not null default 0, checkpoint text, digest text, savedAt integer,
  activeAt integer not null, checkedAt integer not null default 0
) strict;
create index player_due on player(state, checkedAt);
create table identity (provider text not null, subject text not null, player text not null, credential text, primary key (provider, subject)) strict;
create index identity_player on identity(player);
create table registration (digest text primary key, player text not null, used integer not null default 0) strict;
create table challenge (id text primary key, purpose text not null, installation text not null, player text, nonce text not null, expires integer not null, consumed integer) strict;
create table session (
  id text primary key, player text not null, device text not null, deviceName text not null, installation text,
  access text not null unique, accessExpires integer not null, refreshExpires integer not null, lastSeen integer not null, revoked integer
) strict;
create index session_player on session(player, device);
create table refresh (digest text primary key, session text not null, replaced integer, expires integer not null) strict;
create index refresh_session on refresh(session);
create table stepup (digest text primary key, player text not null, session text not null, expires integer not null) strict;
create table tombstone (player text primary key, at integer not null) strict;
create table deletion (id text primary key, player text not null, secret text not null, key text not null unique, body text not null, stage text not null, accepted integer not null, updated integer not null, completed integer) strict;

create table catalog (id text primary key, digest text not null unique, body text not null, state text not null, activated integer, replaced integer) strict;
create table transition (source text not null, target text not null, primary key (source, target)) strict;
create table policy (revision integer primary key, active text not null references catalog(id), stopped text not null, at integer not null) strict;
insert into catalog values ('foundation.1', 'a320015d830a834a40f9ebddf8a68d51c76ef76cb29a2d17c0baebc8c6a1b1d2', '{"awaySeconds":7200,"boost":{"cooldown":120,"cyclesFactor":2,"duration":10,"opsFactor":3},"catalogId":"foundation.1","coreBase":"40","coreRate":8,"maxLevel":1000,"memoryBase":"30","memoryRate":12,"milestones":[{"feature":"logicGate","operations":"1000"},{"feature":"register","operations":"10000"}],"minimumBuild":1,"research":{"baseCost":"200","bonusBps":500,"feature":"parallelism","limit":10,"seconds":180,"unlock":"1000"},"ruleVersion":1,"startCycles":"100","stateVersion":1}', 'active', 0, null);
insert into policy values (1, 'foundation.1', '[]', 0);

create table benefit (id text primary key, player text not null, kind text not null, item text not null, caseId text not null, version integer not null, status text not null, unique (player, item, caseId)) strict;

create table proposal (
  id text primary key, kind text not null, target text not null, payload text not null, digest text not null, operator text not null, approvals integer not null,
  created integer not null, expires integer not null, status text not null, job text
) strict;
create table setting (name text primary key, value text not null) strict;
create table request (scope text not null, key text not null, player text, digest text not null, status integer not null, outcome text, sealed text, expires integer not null, primary key (scope, key)) strict;
create index request_expires on request(expires);
create table work (
  id text primary key, type text not null, player text, payload text not null, state text not null default 'queued', reason text, attempt integer not null default 0,
  due integer not null, created integer not null
) strict;
create index work_due on work(state, due);
create table audit (
  id text primary key, operator text not null, role text not null, action text not null, reason text not null, subjectRef text not null, requestId text not null,
  before text, after text, result text not null, incident text, at integer not null
) strict;
create index audit_subject on audit(subjectRef, at);
create index audit_at on audit(at);
create table recovery (player text primary key, generation integer not null, revision integer not null, digest text not null, manifest text not null, savedAt integer not null) strict;
create table backup (key text primary key, player text not null, kind text not null, generation integer not null, revision integer not null, digest text not null, at integer not null) strict;
create index backup_player on backup(player, kind, at);
create table recoveryEvidence (id text primary key, player text not null, generation integer not null, revision integer not null, checkpoint text not null, received integer not null) strict;
create index evidence_player on recoveryEvidence(player);
create table dead (id text primary key, body text not null, due integer not null) strict;
create table rate (key text primary key, count integer not null, ends integer not null) strict;
create table traffic (minute integer primary key, requests integer not null, errors integer not null) strict;
