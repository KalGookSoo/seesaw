-- PostgreSQL: 옛 ACL 권한 테이블 tb_permission을 사용 중단 표시 이름으로 바꾼다(#196).
-- 서버는 #196 배포 후 tb_permission을 읽지 않는다. 반드시 #196 코드 배포 후에 실행한다.
-- DROP하지 않고 이름만 바꿔 데이터를 보존한다. 테이블 삭제는 보존 기간이 지난 뒤 별도로 결정한다.
-- 시퀀스는 없다(id는 애플리케이션이 생성하는 UUID). 외래키·인덱스는 엔티티와 DDL에 정의되어 있지 않고 기본키만 있다.
-- Spring Security ACL 테이블(acl_sid, acl_class, acl_object_identity, acl_entry)은 코드·SQL 어디에도 없으므로 다루지 않는다.
--   단, 1-4 확인 쿼리에서 운영 DB에 실제로 존재하는지 함께 확인한다.

-- =====================================================================
-- 1. 사전 확인 (조회만 한다)
-- =====================================================================

-- 1-1. 테이블과 건수
SELECT count(*) AS permission_rows FROM tb_permission;

-- 1-2. 테이블에 걸린 제약(기본키 이름 확인: 기본값은 tb_permission_pkey)
SELECT conname, contype, pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'tb_permission'::regclass;

-- 1-3. 다른 테이블이 tb_permission을 참조하는 외래키(결과가 없어야 한다)
SELECT conrelid::regclass AS referencing_table, conname
FROM pg_constraint
WHERE confrelid = 'tb_permission'::regclass;

-- 1-4. 인덱스
SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'tb_permission';

-- 1-5. tb_permission에 의존하는 뷰·머티리얼라이즈드 뷰(결과가 없어야 한다)
SELECT DISTINCT dependent.relname AS dependent_view, dependent.relkind
FROM pg_depend d
JOIN pg_rewrite r ON r.oid = d.objid
JOIN pg_class dependent ON dependent.oid = r.ev_class
WHERE d.refobjid = 'tb_permission'::regclass
  AND dependent.oid <> 'tb_permission'::regclass;

SELECT table_schema, table_name
FROM information_schema.view_table_usage
WHERE table_name = 'tb_permission';

-- 1-6. 연결된 시퀀스(결과가 없어야 한다)
SELECT pg_get_serial_sequence('tb_permission', 'id') AS id_sequence;

-- 1-7. ACL 테이블 존재 여부(결과가 없으면 할 일 없음)
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_name IN ('acl_sid', 'acl_class', 'acl_object_identity', 'acl_entry');

-- =====================================================================
-- 2. 백업 (셸에서 실행)
-- =====================================================================
-- pg_dump -h <host> -U <user> -d <database> -t public.tb_permission -Fc -f tb_permission_20261210.dump
-- 복원: pg_restore -h <host> -U <user> -d <database> tb_permission_20261210.dump

-- =====================================================================
-- 3. 이름 변경
-- =====================================================================
-- 1-2에서 확인한 기본키 이름이 tb_permission_pkey가 아니면 해당 줄의 이름을 맞춘다.
BEGIN;

ALTER TABLE tb_permission RENAME TO tb_permission_deprecated_20261210;
ALTER TABLE tb_permission_deprecated_20261210
    RENAME CONSTRAINT tb_permission_pkey TO tb_permission_deprecated_20261210_pkey;
COMMENT ON TABLE tb_permission_deprecated_20261210 IS
    'DEPRECATED 2026-12-10 (#196): 옛 ACL 권한. 서버 미사용, 카테고리 권한은 tb_category_authority 사용. 삭제 예정';

COMMIT;

-- 확인
SELECT to_regclass('tb_permission') AS old_name, to_regclass('tb_permission_deprecated_20261210') AS new_name;

-- =====================================================================
-- 4. 롤백 (이름 되돌리기)
-- =====================================================================
-- BEGIN;
-- ALTER TABLE tb_permission_deprecated_20261210
--     RENAME CONSTRAINT tb_permission_deprecated_20261210_pkey TO tb_permission_pkey;
-- ALTER TABLE tb_permission_deprecated_20261210 RENAME TO tb_permission;
-- COMMENT ON TABLE tb_permission IS '권한';
-- COMMIT;
