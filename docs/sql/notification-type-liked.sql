-- PostgreSQL: 좋아요 알림 유형(LIKED) 추가에 맞춰 알림 유형 CHECK 제약을 갱신한다(#211).
-- notification-preference-web-push.sql 다음, seesaw-api 배포 전에 실행한다. 제약이 옛 값만 허용하면 좋아요 요청이 커밋된 뒤 알림 저장에서 실패한다.

-- 1) 실행 전 확인: 아래 목록에 없는 유형이 이미 저장돼 있으면 제약 추가가 실패하므로 먼저 확인한다.
SELECT type, count(*) FROM tb_notification GROUP BY type;
SELECT type, count(*) FROM tb_notification_preference GROUP BY type; -- 테이블이 없으면 이 줄은 건너뛴다.

-- 2) 제약 갱신
BEGIN;

ALTER TABLE IF EXISTS tb_notification DROP CONSTRAINT IF EXISTS tb_notification_type_check;
ALTER TABLE IF EXISTS tb_notification ADD CONSTRAINT tb_notification_type_check CHECK (type IN (
    'ARTICLE_CREATED', 'REPLY_CREATED', 'REPORT_CREATED', 'INQUIRY_CREATED', 'ARTICLE_UPDATED',
    'ARTICLE_DELETED', 'SCHEDULE_UPDATED', 'SCHEDULE_REMINDER', 'LIKED'
));

ALTER TABLE IF EXISTS tb_notification_preference DROP CONSTRAINT IF EXISTS tb_notification_preference_type_check;
ALTER TABLE IF EXISTS tb_notification_preference ADD CONSTRAINT tb_notification_preference_type_check CHECK (type IN (
    'ARTICLE_CREATED', 'REPLY_CREATED', 'REPORT_CREATED', 'INQUIRY_CREATED', 'ARTICLE_UPDATED',
    'ARTICLE_DELETED', 'SCHEDULE_UPDATED', 'SCHEDULE_REMINDER', 'LIKED'
));

COMMIT;
