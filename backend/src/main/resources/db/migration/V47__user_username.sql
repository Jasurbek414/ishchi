-- Adds Telegram-style unique case-insensitive @username handle on users.
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS username VARCHAR(32);

CREATE UNIQUE INDEX IF NOT EXISTS uk_users_username_lower
    ON users (LOWER(username))
    WHERE username IS NOT NULL;
