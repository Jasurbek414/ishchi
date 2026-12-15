ALTER TABLE notifications
    ADD COLUMN IF NOT EXISTS thread_id BIGINT;

CREATE INDEX IF NOT EXISTS idx_notifications_user_type_thread
    ON notifications (user_id, type, thread_id);
