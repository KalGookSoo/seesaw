-- PostgreSQL: 로컬 및 운영 DB에 애플리케이션 배포 전에 각각 적용합니다.
-- 기존 행은 0으로 초기화되며, 기존 BACKOFFICE JWT는 재인증이 필요합니다.
ALTER TABLE tb_user ADD COLUMN backoffice_token_version BIGINT NOT NULL DEFAULT 0;
COMMENT ON COLUMN tb_user.backoffice_token_version IS '백오피스 JWT 무효화 버전';
