-- #172 / site members: manually review accounts with MANAGER or STAFF but no USER at that site.
SELECT DISTINCT m.user_id, u.username, m.site_id, s.name AS site_name
FROM tb_role_mapping m
JOIN tb_user u ON u.id = m.user_id
JOIN tb_site s ON s.id = m.site_id
JOIN tb_role operator_role ON operator_role.id = m.role_id
WHERE operator_role.name IN ('ROLE_MANAGER', 'ROLE_STAFF')
  AND NOT EXISTS (
      SELECT 1 FROM tb_role_mapping member
      JOIN tb_role member_role ON member_role.id = member.role_id
      WHERE member.user_id = m.user_id AND member.site_id = m.site_id AND member_role.name = 'ROLE_USER'
  )
ORDER BY s.name, u.username;

-- Candidate backfill: do not run until the preview is reviewed for this environment.
-- created_date records backfill time, not historical site join time; do not interpret it as original join time.
-- INSERT INTO tb_role_mapping (id, user_id, site_id, role_id, created_date, version)
-- SELECT gen_random_uuid()::text, candidate.user_id, candidate.site_id, user_role.id, CURRENT_TIMESTAMP, 0
-- FROM (
--     SELECT DISTINCT m.user_id, m.site_id
--     FROM tb_role_mapping m JOIN tb_role r ON r.id = m.role_id
--     WHERE r.name IN ('ROLE_MANAGER', 'ROLE_STAFF') AND m.user_id IS NOT NULL AND m.site_id IS NOT NULL
-- ) candidate
-- CROSS JOIN tb_role user_role
-- WHERE user_role.name = 'ROLE_USER'
--   AND NOT EXISTS (SELECT 1 FROM tb_role_mapping member WHERE member.user_id = candidate.user_id
--                   AND member.site_id = candidate.site_id AND member.role_id = user_role.id)
-- ON CONFLICT (user_id, site_id, role_id) DO NOTHING;
