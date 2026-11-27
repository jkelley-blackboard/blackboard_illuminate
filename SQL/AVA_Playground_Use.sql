-- ============================================================
-- AVA AI Playground Use
--
-- Per person: AI Playground visits and messages sent, with the person's
-- institution role, from Ultra Events click telemetry in
-- CDM_TLM.ULTRA_EVENTS.
--
-- AI Playground is part of AVA (AI Virtual Assistant). It opens from the
-- Tools page, not from a course, so its events carry no course context:
-- there is no course or course-role breakdown, and instructor vs. student
-- comes from PERSON.INSTITUTION_ROLE instead.
--
-- Events used:
--   /ai-playground                              page opened (one per visit)
--   base.tools.aiPlayground.footer.sendButton   one message sent
--   base.tools.aiPlayground.footer.modelSelector.<model>
--                                               a model chosen from the list
-- messages_sent counts send-button clicks. No prompt or response text is
-- in Illuminate.
--
-- Author  : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--           jeff.kelley@blackboard.com
-- Date    : 2026-11-27
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        '2026-01-01'::DATE AS activity_start_date   -- edit to change the reporting window
)

SELECT
    per.stage['user_id']::text                                              AS user_id,
    per.email                                                               AS email,
    per.institution_role                                                    AS institution_role,
    COUNT_IF(ue.data:objectId::string = '/ai-playground')                   AS visits,
    COUNT_IF(ue.data:objectId::string ILIKE '%aiPlayground.footer.sendButton') AS messages_sent,
    ARRAY_AGG(DISTINCT REGEXP_SUBSTR(ue.data:objectId::string,
              'aiPlayground\\.footer\\.modelSelector\\.(.+)$', 1, 1, 'e', 1)) AS models_chosen,
    MIN(ue.event_time)::DATE                                                AS first_used,
    MAX(ue.event_time)::DATE                                                AS last_used

FROM CDM_TLM.ultra_events ue
CROSS JOIN params
JOIN CDM_LMS.person per
  ON per.stage['uuid']::text = ue.data:userId::text   -- ULTRA_EVENTS userId is the person uuid

WHERE ue.event_time > params.activity_start_date
  AND (   ue.data:objectId::string = '/ai-playground'
       OR ue.data:objectId::string ILIKE '%aiPlayground.footer.%')

GROUP BY user_id, email, institution_role
ORDER BY messages_sent DESC;
