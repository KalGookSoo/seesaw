-- PostgreSQL: 카테고리별 사용자·비로그인 사용자 권한.
-- 실행 전 tb_category.id 타입과 기존 동명 테이블 유무를 확인한다.
-- 기존 tb_permission은 변경하거나 이행하지 않는다.
CREATE TABLE tb_category_authority (
    id varchar(36) PRIMARY KEY,
    category_id varchar(36) NOT NULL REFERENCES tb_category(id) ON DELETE CASCADE,
    role_name varchar(32) NOT NULL,
    authority_name varchar(64) NOT NULL,
    created_by varchar(255),
    created_ip varchar(45),
    created_date timestamp(6),
    last_modified_by varchar(255),
    last_modified_ip varchar(45),
    last_modified_date timestamp(6),
    version integer NOT NULL DEFAULT 0,
    CONSTRAINT uq_category_authority UNIQUE (category_id, role_name, authority_name),
    CONSTRAINT ck_category_authority_role_action CHECK (
        (role_name = 'ROLE_USER' AND authority_name IN ('ARTICLE_READ', 'ARTICLE_CREATE'))
        OR (role_name = 'ROLE_ANONYMOUS' AND authority_name = 'ARTICLE_READ')
    )
);
COMMENT ON TABLE tb_category_authority IS '카테고리별 이용 권한';
COMMENT ON COLUMN tb_category_authority.category_id IS '대상 카테고리';
COMMENT ON COLUMN tb_category_authority.role_name IS '대상 역할';
COMMENT ON COLUMN tb_category_authority.authority_name IS '허용 행위';

-- 권한 레코드가 없는 경우 기본 거부한다. 기존 데이터 이행 DML은 실행하지 않는다.
