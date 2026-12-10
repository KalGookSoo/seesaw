-- PostgreSQL: 문의·신고 저장과 처리 이력. 초안이며 docs/helpdesk-ticket.md의 결정 사항(D1~D6) 확정 후 실행한다.
-- 실행 전 tb_site.id, tb_user.id 타입과 기존 동명 테이블 유무를 확인한다.
CREATE TABLE tb_helpdesk_ticket (
    id varchar(36) PRIMARY KEY,
    site_id varchar(36) NOT NULL REFERENCES tb_site(id),
    user_id varchar(36) REFERENCES tb_user(id) ON DELETE SET NULL,
    type varchar(16) NOT NULL,
    title varchar(255) NOT NULL,
    content text NOT NULL,
    reply_email varchar(255) NOT NULL,
    status varchar(16) NOT NULL DEFAULT 'RECEIVED',
    created_by varchar(255),
    created_ip varchar(45),
    created_date timestamp(6),
    last_modified_by varchar(255),
    last_modified_ip varchar(45),
    last_modified_date timestamp(6),
    version integer NOT NULL DEFAULT 0,
    CONSTRAINT ck_helpdesk_ticket_type CHECK (type IN ('INQUIRY', 'REPORT')),
    CONSTRAINT ck_helpdesk_ticket_status CHECK (status IN ('RECEIVED', 'IN_PROGRESS', 'RESOLVED'))
);
CREATE INDEX ix_helpdesk_ticket_site_created ON tb_helpdesk_ticket (site_id, created_date);
CREATE INDEX ix_helpdesk_ticket_site_type_status ON tb_helpdesk_ticket (site_id, type, status);
COMMENT ON TABLE tb_helpdesk_ticket IS '문의·신고';
COMMENT ON COLUMN tb_helpdesk_ticket.site_id IS '접수 사이트';
COMMENT ON COLUMN tb_helpdesk_ticket.user_id IS '작성자';
COMMENT ON COLUMN tb_helpdesk_ticket.type IS '유형(INQUIRY, REPORT)';
COMMENT ON COLUMN tb_helpdesk_ticket.title IS '문의 제목 또는 신고 사유';
COMMENT ON COLUMN tb_helpdesk_ticket.content IS '본문';
COMMENT ON COLUMN tb_helpdesk_ticket.reply_email IS '접수 시점 회신 이메일';
COMMENT ON COLUMN tb_helpdesk_ticket.status IS '처리 상태(RECEIVED, IN_PROGRESS, RESOLVED)';

CREATE TABLE tb_helpdesk_ticket_history (
    id varchar(36) PRIMARY KEY,
    ticket_id varchar(36) NOT NULL REFERENCES tb_helpdesk_ticket(id) ON DELETE CASCADE,
    from_status varchar(16) NOT NULL,
    to_status varchar(16) NOT NULL,
    memo text,
    created_by varchar(255),
    created_ip varchar(45),
    created_date timestamp(6),
    last_modified_by varchar(255),
    last_modified_ip varchar(45),
    last_modified_date timestamp(6),
    version integer NOT NULL DEFAULT 0
);
CREATE INDEX ix_helpdesk_ticket_history_ticket ON tb_helpdesk_ticket_history (ticket_id, created_date);
COMMENT ON TABLE tb_helpdesk_ticket_history IS '문의·신고 처리 이력';
COMMENT ON COLUMN tb_helpdesk_ticket_history.ticket_id IS '대상 문의·신고';
COMMENT ON COLUMN tb_helpdesk_ticket_history.from_status IS '변경 전 상태';
COMMENT ON COLUMN tb_helpdesk_ticket_history.to_status IS '변경 후 상태';
COMMENT ON COLUMN tb_helpdesk_ticket_history.memo IS '내부 처리 메모';

-- 기존 메일로만 접수된 건은 이행하지 않는다.
