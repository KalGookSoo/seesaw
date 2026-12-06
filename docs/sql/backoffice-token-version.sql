-- PostgreSQL: 백오피스 토큰 상태 테이블. tb_user 변경 없음.
CREATE TABLE tb_backoffice_token_state (
    id varchar(36) PRIMARY KEY,
    user_id varchar(36) NOT NULL UNIQUE REFERENCES tb_user(id) ON DELETE CASCADE,
    token_version bigint NOT NULL DEFAULT 0,
    created_by varchar(255), created_ip varchar(45), created_date timestamp,
    last_modified_by varchar(255), last_modified_ip varchar(45), last_modified_date timestamp,
    version integer NOT NULL DEFAULT 0
);
COMMENT ON TABLE tb_backoffice_token_state IS '백오피스 토큰 상태';
COMMENT ON COLUMN tb_backoffice_token_state.token_version IS '토큰 무효화 버전';
-- 기존 계정은 최초 백오피스 sign-in 시 트랜잭션 내에서 상태가 생성됩니다.
