-- #172 사전 점검: 결과가 있으면 중복을 조사·정리한 뒤 고유 인덱스를 적용한다.
-- NULL이 포함된 행은 별도 조사한다. 데이터 삭제는 자동으로 수행하지 않는다.
SELECT user_id, site_id, role_id, COUNT(*) AS duplicate_count
FROM tb_role_mapping
GROUP BY user_id, site_id, role_id
HAVING COUNT(*) > 1;

SELECT id, user_id, site_id, role_id
FROM tb_role_mapping
WHERE user_id IS NULL OR site_id IS NULL OR role_id IS NULL;

-- 사용자가 고유 인덱스를 적용했다고 확인했다. 다른 환경에 실행하기 전 현재 인덱스와 중복을 확인한다.
-- CONCURRENTLY는 트랜잭션 블록 안에서 실행할 수 없다.
-- CREATE UNIQUE INDEX CONCURRENTLY uq_tb_role_mapping_user_site_role
--     ON tb_role_mapping (user_id, site_id, role_id);
