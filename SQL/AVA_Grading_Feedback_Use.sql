-- ============================================================
-- AVA Grading Feedback Use
--
-- Per course and grader: how often the two AVA (AI Virtual Assistant)
-- grading features were used, and how often the grader kept the AI's
-- suggestion. From Ultra Events click telemetry in CDM_TLM.ULTRA_EVENTS.
--
--   Summarize rubric feedback: drafts overall feedback from the rubric.
--   Rewrite feedback:          rewrites the grader's own overall feedback.
--
-- How events are classified: both features log a click whose objectId
-- contains "generateAITextContent", followed by the feature and, for the
-- follow-up choice, the action:
--   ...generateAITextContent.summarize            suggestion requested
--   ...generateAITextContent.summarize.apply      suggestion kept
--   ...generateAITextContent.summarize.replace    suggestion kept
--   ...generateAITextContent.rewrite              suggestion requested
--   ...generateAITextContent.rewrite.replace      suggestion kept
--   ....discard / ....tryAgain                    rejected / regenerated
-- The part before "generateAITextContent" is the screen the button sits on,
-- and it changes with the Ultra interface (a toolbar variant appeared in
-- late 2026, plus a group individual-feedback variant), so this query
-- matches on the ending only.
--
-- What "kept" means: the grader accepted the suggestion into the feedback
-- box. It doesn't show whether they edited it afterward or posted it. No
-- feedback text, prompt or AI output is in Illuminate.
--
-- Graders: every person whose click joins to a membership in the course is
-- included, with their course role, so teaching assistants and graders show
-- up as well as instructors. Clicks from people with no membership in the
-- course (for example a system administrator) show a NULL role.
--
-- Author  : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--           jeff.kelley@blackboard.com
-- Date    : 2026-11-27
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        '2025-08-01'::DATE AS activity_start_date   -- edit to change the reporting window
),

ava_events AS (
    SELECT
        ue.event_time,
        ue.data:userId::string                                   AS user_uuid,
        REGEXP_SUBSTR(ue.data:contextId::string, '[0-9]+')       AS course_source_id,
        REGEXP_SUBSTR(ue.data:interactionUrl::string,
                      'contentId=(_[0-9]+_[0-9]+)', 1, 1, 'e', 1) AS assessment_id,
        REGEXP_SUBSTR(ue.data:interactionUrl::string,
                      'attemptId=(_[0-9]+_[0-9]+)', 1, 1, 'e', 1) AS attempt_id,
        REGEXP_SUBSTR(ue.data:objectId::string,
                      'generateAITextContent\\.(summarize|rewrite)', 1, 1, 'e', 1) AS feature,
        COALESCE(REGEXP_SUBSTR(ue.data:objectId::string,
                      'generateAITextContent\\.(summarize|rewrite)\\.([A-Za-z]+)$', 1, 1, 'e', 2),
                 'request')                                      AS action
    FROM CDM_TLM.ultra_events ue
    CROSS JOIN params
    WHERE ue.event_time > params.activity_start_date
      AND ue.data:objectId::string ILIKE '%generateAITextContent.%'
),

-- One membership per person per course, live first
memberships AS (
    SELECT pc.person_id, pc.course_id, pc.course_role
    FROM CDM_LMS.person_course pc
    QUALIFY ROW_NUMBER() OVER (PARTITION BY pc.course_id, pc.person_id
                               ORDER BY pc.row_deleted_time DESC NULLS FIRST) = 1
)

SELECT
    crs.course_number                                                      AS course_id,
    crs.name                                                               AS course_name,
    per.stage['user_id']::text                                             AS grader_user_id,
    per.email                                                              AS grader_email,
    m.course_role                                                          AS grader_course_role,
    COUNT_IF(e.feature = 'summarize' AND e.action = 'request')             AS summarize_requests,
    COUNT_IF(e.feature = 'summarize' AND e.action IN ('apply', 'replace')) AS summarize_kept,
    COUNT_IF(e.feature = 'rewrite'   AND e.action = 'request')             AS rewrite_requests,
    COUNT_IF(e.feature = 'rewrite'   AND e.action = 'replace')             AS rewrite_kept,
    COUNT_IF(e.action = 'discard')                                         AS suggestions_discarded,
    COUNT_IF(e.action = 'tryAgain')                                        AS suggestions_regenerated,
    COUNT(DISTINCT e.assessment_id)                                        AS assessments,
    COUNT(DISTINCT e.attempt_id)                                           AS attempts,
    MIN(e.event_time)::DATE                                                AS first_used,
    MAX(e.event_time)::DATE                                                AS last_used

FROM ava_events e
JOIN CDM_LMS.course crs
  ON crs.source_id = e.course_source_id
JOIN CDM_LMS.person per
  ON per.stage['uuid']::text = e.user_uuid        -- ULTRA_EVENTS userId is the person uuid
LEFT JOIN memberships m
  ON m.person_id = per.id
 AND m.course_id = crs.id

WHERE e.feature IS NOT NULL

GROUP BY crs.course_number, crs.name, grader_user_id, grader_email, m.course_role
ORDER BY summarize_requests + rewrite_requests DESC;
