-- PostgreSQL: 알림 수신 설정과 웹 푸시 구독 테이블(운영 DB에 없을 때만 만든다).
-- 운영은 ddl-auto: none이라 엔티티(NotificationPreference, WebPushSubscription)만 추가되고 테이블이 만들어지지 않았을 수 있다.
-- notification-type-liked.sql보다 먼저 실행한다.

-- 1) 실행 전 확인: 알림 관련 테이블이 어느 스키마에 있는지 본다.
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_name LIKE 'tb_notification%' OR table_name = 'tb_web_push_subscription'
ORDER BY table_name;

-- 2) 없는 테이블만 만든다.
BEGIN;

CREATE TABLE IF NOT EXISTS tb_notification_preference (
    id varchar(36) PRIMARY KEY,
    created_by varchar(255), created_ip varchar(45), created_date timestamp,
    last_modified_by varchar(255), last_modified_ip varchar(45), last_modified_date timestamp,
    version integer NOT NULL DEFAULT 0,
    site_id varchar(36) NOT NULL REFERENCES tb_site(id),
    user_id varchar(36) NOT NULL REFERENCES tb_user(id),
    type varchar(50) NOT NULL,
    in_app_enabled boolean NOT NULL DEFAULT true,
    web_push_enabled boolean NOT NULL DEFAULT false,
    email_enabled boolean NOT NULL DEFAULT false,
    CONSTRAINT uk_notification_preference_user_type UNIQUE (site_id, user_id, type),
    CONSTRAINT tb_notification_preference_type_check CHECK (type IN (
        'ARTICLE_CREATED', 'REPLY_CREATED', 'REPORT_CREATED', 'INQUIRY_CREATED', 'ARTICLE_UPDATED',
        'ARTICLE_DELETED', 'SCHEDULE_UPDATED', 'SCHEDULE_REMINDER', 'LIKED'
    ))
);
CREATE INDEX IF NOT EXISTS idx_notification_preference_user ON tb_notification_preference (site_id, user_id);
COMMENT ON TABLE tb_notification_preference IS '알림 수신 설정';
COMMENT ON COLUMN tb_notification_preference.site_id IS '사이트 식별자';
COMMENT ON COLUMN tb_notification_preference.user_id IS '계정 식별자';
COMMENT ON COLUMN tb_notification_preference.type IS '알림 유형';
COMMENT ON COLUMN tb_notification_preference.in_app_enabled IS '서비스 내부 알림함·알림 벨 활성화 여부';
COMMENT ON COLUMN tb_notification_preference.web_push_enabled IS '웹 푸시 알림 활성화 여부';
COMMENT ON COLUMN tb_notification_preference.email_enabled IS '이메일 알림 활성화 여부';

CREATE TABLE IF NOT EXISTS tb_web_push_subscription (
    id varchar(36) PRIMARY KEY,
    created_by varchar(255), created_ip varchar(45), created_date timestamp,
    last_modified_by varchar(255), last_modified_ip varchar(45), last_modified_date timestamp,
    version integer NOT NULL DEFAULT 0,
    site_id varchar(36) NOT NULL REFERENCES tb_site(id),
    user_id varchar(36) NOT NULL REFERENCES tb_user(id),
    endpoint varchar(512) NOT NULL,
    p256dh varchar(256) NOT NULL,
    auth varchar(128) NOT NULL,
    user_agent varchar(512),
    enabled boolean NOT NULL DEFAULT true,
    last_used_at timestamp,
    CONSTRAINT uk_web_push_subscription_endpoint UNIQUE (endpoint)
);
CREATE INDEX IF NOT EXISTS idx_web_push_subscription_site ON tb_web_push_subscription (site_id);
CREATE INDEX IF NOT EXISTS idx_web_push_subscription_user ON tb_web_push_subscription (user_id);
CREATE INDEX IF NOT EXISTS idx_web_push_subscription_site_user ON tb_web_push_subscription (site_id, user_id);
COMMENT ON TABLE tb_web_push_subscription IS '웹 푸시 구독';
COMMENT ON COLUMN tb_web_push_subscription.site_id IS '사이트';
COMMENT ON COLUMN tb_web_push_subscription.user_id IS '구독 사용자';
COMMENT ON COLUMN tb_web_push_subscription.endpoint IS 'PushSubscription endpoint';
COMMENT ON COLUMN tb_web_push_subscription.p256dh IS 'PushSubscription p256dh 공개 키';
COMMENT ON COLUMN tb_web_push_subscription.auth IS 'PushSubscription auth secret';
COMMENT ON COLUMN tb_web_push_subscription.user_agent IS '브라우저 User-Agent';
COMMENT ON COLUMN tb_web_push_subscription.enabled IS '활성 여부';
COMMENT ON COLUMN tb_web_push_subscription.last_used_at IS '마지막 사용 일시';

COMMIT;
