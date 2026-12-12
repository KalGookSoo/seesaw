-- PostgreSQL: 1:1 문의·신고·비즈니스 문의 접수 테이블(#208).
-- 운영은 ddl-auto: none이라 seesaw-api 배포 전에 먼저 실행한다. 기존 테이블은 변경하지 않는다.
-- 첨부파일은 기존 tb_attachment.reference_id에 이 테이블의 id를 저장한다.

BEGIN;

CREATE TABLE IF NOT EXISTS tb_helpdesk_ticket (
    id varchar(36) PRIMARY KEY,
    created_by varchar(255), created_ip varchar(45), created_date timestamp,
    last_modified_by varchar(255), last_modified_ip varchar(45), last_modified_date timestamp,
    version integer NOT NULL DEFAULT 0,
    site_id varchar(36) REFERENCES tb_site(id) ON DELETE SET NULL,
    type varchar(20) NOT NULL,
    title varchar(255) NOT NULL,
    content text NOT NULL,
    author_name varchar(255) NOT NULL,
    reply_email varchar(255) NOT NULL,
    CONSTRAINT tb_helpdesk_ticket_type_check CHECK (type IN ('INQUIRY', 'REPORT', 'BUSINESS'))
);
CREATE INDEX IF NOT EXISTS idx_helpdesk_ticket_site ON tb_helpdesk_ticket (site_id, created_date);
CREATE INDEX IF NOT EXISTS idx_helpdesk_ticket_type ON tb_helpdesk_ticket (type, created_date);
COMMENT ON TABLE tb_helpdesk_ticket IS '문의·신고';
COMMENT ON COLUMN tb_helpdesk_ticket.site_id IS '접수 사이트(비즈니스 문의는 없음)';
COMMENT ON COLUMN tb_helpdesk_ticket.type IS '유형(INQUIRY 1:1 문의, REPORT 신고, BUSINESS 비즈니스 문의)';
COMMENT ON COLUMN tb_helpdesk_ticket.title IS '제목 또는 신고 사유';
COMMENT ON COLUMN tb_helpdesk_ticket.content IS '본문';
COMMENT ON COLUMN tb_helpdesk_ticket.author_name IS '작성자 이름';
COMMENT ON COLUMN tb_helpdesk_ticket.reply_email IS '접수 시점 회신 이메일';

COMMIT;
