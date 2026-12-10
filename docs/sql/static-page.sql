-- PostgreSQL: 정적 페이지 테이블과 카테고리 연결 컬럼 (KalGookSoo/seesaw#215, #221)
-- 운영은 ddl-auto: none이라 엔티티(StaticPage, Category.staticPageId)만 추가되고 스키마가 만들어지지 않는다.
-- 운영 반영은 사용자가 직접 실행한다. 여러 번 실행해도 안전하도록 IF NOT EXISTS를 사용한다.

-- 1) 실행 전 확인
SELECT table_schema, table_name FROM information_schema.tables WHERE table_name = 'tb_static_page';
SELECT column_name FROM information_schema.columns WHERE table_name = 'tb_category' AND column_name = 'static_page_id';

BEGIN;

CREATE TABLE IF NOT EXISTS tb_static_page (
    id varchar(36) PRIMARY KEY,
    created_by varchar(255), created_ip varchar(45), created_date timestamp,
    last_modified_by varchar(255), last_modified_ip varchar(45), last_modified_date timestamp,
    version integer NOT NULL DEFAULT 0,
    site_id varchar(36) NOT NULL REFERENCES tb_site(id),
    slug varchar(100) NOT NULL,
    title varchar(255) NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'DRAFT',
    draft_json text,
    published_json text,
    published_html text,
    published_at timestamp,
    published_by varchar(255),
    meta_description varchar(300),
    og_image_url varchar(500),
    CONSTRAINT uk_static_page_site_slug UNIQUE (site_id, slug),
    CONSTRAINT tb_static_page_status_check CHECK (status IN ('DRAFT', 'PUBLISHED'))
);
CREATE INDEX IF NOT EXISTS idx_static_page_site ON tb_static_page (site_id);
COMMENT ON TABLE tb_static_page IS '정적 페이지';
COMMENT ON COLUMN tb_static_page.site_id IS '사이트';
COMMENT ON COLUMN tb_static_page.slug IS '사이트 내 고유 주소 이름';
COMMENT ON COLUMN tb_static_page.title IS '제목';
COMMENT ON COLUMN tb_static_page.status IS '게시 상태';
COMMENT ON COLUMN tb_static_page.draft_json IS '임시저장 문서(tiptap JSON)';
COMMENT ON COLUMN tb_static_page.published_json IS '게시 문서(tiptap JSON)';
COMMENT ON COLUMN tb_static_page.published_html IS '게시 HTML(서버 정제)';
COMMENT ON COLUMN tb_static_page.published_at IS '게시일시';
COMMENT ON COLUMN tb_static_page.published_by IS '게시자';
COMMENT ON COLUMN tb_static_page.meta_description IS '검색엔진 설명';
COMMENT ON COLUMN tb_static_page.og_image_url IS '공유 이미지 URL';

ALTER TABLE tb_category ADD COLUMN IF NOT EXISTS static_page_id varchar(36);
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_category_static_page') THEN
        ALTER TABLE tb_category ADD CONSTRAINT fk_category_static_page
            FOREIGN KEY (static_page_id) REFERENCES tb_static_page(id) ON DELETE SET NULL;
    END IF;
END $$;
CREATE INDEX IF NOT EXISTS idx_category_static_page ON tb_category (static_page_id);
COMMENT ON COLUMN tb_category.static_page_id IS '연결 정적 페이지 식별자(STATIC_CONTENT 카테고리 전용)';

COMMIT;
