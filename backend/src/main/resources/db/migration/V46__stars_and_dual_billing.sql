-- Adds dual-currency Star balance, reward tracking flags, star ledger, and billing rules.
ALTER TABLE wallet_accounts
    ADD COLUMN IF NOT EXISTS stars_balance BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS registration_bonus_granted BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS verification_bonus_granted BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS daily_chat_stars_date DATE,
    ADD COLUMN IF NOT EXISTS daily_chat_stars_earned BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS daily_activity_stars_date DATE;

ALTER TABLE wallet_transactions
    ALTER COLUMN type TYPE VARCHAR(40);

CREATE TABLE IF NOT EXISTS star_transactions (
    id BIGSERIAL PRIMARY KEY,
    wallet_id BIGINT NOT NULL REFERENCES wallet_accounts(id) ON DELETE CASCADE,
    type VARCHAR(40) NOT NULL,
    amount BIGINT NOT NULL,
    balance_after BIGINT NOT NULL,
    note VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_star_transactions_wallet_created
    ON star_transactions (wallet_id, created_at DESC);

ALTER TABLE app_settings
    ADD COLUMN IF NOT EXISTS stars_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS star_price_uzs NUMERIC(12, 2) NOT NULL DEFAULT 100.00,
    ADD COLUMN IF NOT EXISTS registration_bonus_stars BIGINT NOT NULL DEFAULT 50,
    ADD COLUMN IF NOT EXISTS verification_bonus_stars BIGINT NOT NULL DEFAULT 100,
    ADD COLUMN IF NOT EXISTS chat_bonus_stars BIGINT NOT NULL DEFAULT 2,
    ADD COLUMN IF NOT EXISTS daily_chat_bonus_cap BIGINT NOT NULL DEFAULT 20,
    ADD COLUMN IF NOT EXISTS daily_activity_bonus_stars BIGINT NOT NULL DEFAULT 5,
    ADD COLUMN IF NOT EXISTS job_posting_fee_stars BIGINT NOT NULL DEFAULT 20,
    ADD COLUMN IF NOT EXISTS job_view_fee_stars BIGINT NOT NULL DEFAULT 5,
    ADD COLUMN IF NOT EXISTS allow_star_payment BOOLEAN NOT NULL DEFAULT TRUE;
