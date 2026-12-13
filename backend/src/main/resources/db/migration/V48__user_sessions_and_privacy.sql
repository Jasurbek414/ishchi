ALTER TABLE refresh_tokens
    ADD COLUMN IF NOT EXISTS device_name VARCHAR(120),
    ADD COLUMN IF NOT EXISTS platform VARCHAR(40),
    ADD COLUMN IF NOT EXISTS ip_address VARCHAR(64),
    ADD COLUMN IF NOT EXISTS last_used_at TIMESTAMPTZ;

UPDATE refresh_tokens
SET last_used_at = COALESCE(last_used_at, created_at)
WHERE last_used_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_active
    ON refresh_tokens (user_id, revoked, expires_at);

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS show_online_status BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS hide_phone_in_search BOOLEAN NOT NULL DEFAULT FALSE;
