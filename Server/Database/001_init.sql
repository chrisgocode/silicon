BEGIN;
CREATE TABLE IF NOT EXISTS machines (
    player_id uuid PRIMARY KEY,
    state jsonb NOT NULL,
    CHECK ((state->>'ruleset')::integer = 1),
    CHECK ((state->>'cycles')::bigint >= 0)
);
CREATE TABLE IF NOT EXISTS command_receipts (
    player_id uuid NOT NULL REFERENCES machines(player_id),
    command_id uuid NOT NULL,
    action text NOT NULL,
    expected_revision bigint NOT NULL,
    outcome text NOT NULL,
    resulting_revision bigint NOT NULL,
    processed_at bigint NOT NULL,
    PRIMARY KEY (player_id, command_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS applied_once
    ON command_receipts(player_id, resulting_revision) WHERE outcome = 'applied';
COMMIT;
