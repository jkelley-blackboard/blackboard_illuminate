-- ============================================================
-- Ultra Activity Audit — Example: Who Converted a Course to Ultra
-- Example of using the objectId value from Ultra Events
-- for audit activity investigations.
--
-- Author : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--          jeff.kelley@blackboard.com
-- Date   : 2026-02-20
-- Updated: 2026-12-15 -- moved the course, user, date and tag filters into a
--          params CTE
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
  SELECT
    '%'::VARCHAR                 AS course_id_pattern,  -- Blackboard course ID LIKE pattern
    '%'::VARCHAR                 AS user_id_pattern,    -- Blackboard user ID LIKE pattern
    '2026-02-01'::TIMESTAMP_LTZ  AS start_time,         -- timeframe start
    '2026-02-20'::TIMESTAMP_LTZ  AS end_time,           -- timeframe end
    'course.conversion.statusBar.useUltra.button'::VARCHAR AS object_id  -- analytics tag of the button to audit
)

SELECT
  per.stage:user_id::text AS username,
  cor.course_number AS bb_course_id,
  ue.data:objectId::text AS objectId,
  ue.event_type,
  ue.event_time,
  --ue.data::text   -- uncomment to examine the full data object
FROM CDM_TLM.ultra_events ue
JOIN CDM_LMS.person per
  ON per.stage:uuid::text = ue.data:userId::text
JOIN CDM_LMS.course cor
  ON '_' || cor.source_id || '_1' = ue.data:contextId::text
CROSS JOIN params
WHERE cor.course_number LIKE params.course_id_pattern
  AND per.stage:user_id::text LIKE params.user_id_pattern
  AND ue.event_time BETWEEN params.start_time AND params.end_time
  AND ue.data:objectId::text = params.object_id
ORDER BY ue.event_time DESC;