-- ============================================================
-- AI Design Assistant Use
--
-- Per course, instructor and AI Design Assistant tool: how often the
-- generator was used, and how often the instructor added the generated
-- content to the course or discarded it. From Ultra Events click telemetry
-- in CDM_TLM.ULTRA_EVENTS.
--
-- Tools covered, by the objectId prefix their generator panel uses:
--   outline.generate                        course structure (learning modules)
--   generate.assessment.questions           test questions
--   assessments.generate                    whole assessment
--   assessments.aiConversations.generate    AI Conversation
--   rubric.generate                         rubric
--   discussions.generate                    discussion prompt
--   journals.generate                       journal prompt
--   learningActivity.generateFlashcards     flashcards
--   generate.question.bank                  question bank
--   generate.question.ai.knowledge.check    knowledge check in a document
-- Not covered: AI image generation and document layout suggestions, which
-- log a generate click but no add or discard.
--
-- How clicks are classified, by the ending of the objectId:
--   .add.button / rubric.generate.footer.save.button   added to the course
--   .discard-dialog.dialog.confirm.button              discarded
--   .cancel / .footer.cancel.button                    panel closed (a discard
--                                                      dialog may follow)
--   .form.generate / rubric.generate.panel.generate    generate clicked
--
-- Why "uses" is not the generate click: most panels draft a first result as
-- soon as they open, so many add clicks have no generate click before them
-- (on demo, 24 of 33 rubric saves and about a third of test question adds).
-- A generate click is usually a regenerate after changing options. So a
-- "use" is counted as one browser session in which the person touched that
-- tool's panel. Several uses of the same tool in one session count once,
-- so uses can be lower than added + discarded.
--
-- What this can't show: what was generated, how many items, which preview
-- items were kept (the preview checkboxes log a change with no value), or
-- whether added content was edited or published afterward. No prompt or AI
-- output is in Illuminate. Counts are batches, not individual items.
--
-- People: every person whose click joins to a membership in the course is
-- included, with their course role. Clicks from people with no membership in
-- the course (for example a system administrator) show a NULL role.
--
-- Author  : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--           jeff.kelley@blackboard.com
-- Date    : 2026-12-13
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        '2025-08-01'::DATE AS activity_start_date   -- edit to change the reporting window
),

ada_events AS (
    SELECT
        ue.event_time,
        ue.data:sessionId::string                                AS session_id,
        ue.data:userId::string                                   AS user_uuid,
        REGEXP_SUBSTR(ue.data:contextId::string, '[0-9]+')       AS course_source_id,
        ue.data:objectId::string                                 AS object_id,
        CASE
            WHEN ue.data:objectId::string ILIKE 'outline.generate.%'                     THEN 'Course structure'
            WHEN ue.data:objectId::string ILIKE 'generate.assessment.questions.%'        THEN 'Test questions'
            WHEN ue.data:objectId::string ILIKE 'assessments.aiConversations.generate.%' THEN 'AI Conversation'
            WHEN ue.data:objectId::string ILIKE 'assessments.generate.%'                 THEN 'Assessment'
            WHEN ue.data:objectId::string ILIKE 'rubric.generate.%'
              OR ue.data:objectId::string ILIKE '%rubrics.managementPanel.generate.button'
              OR ue.data:objectId::string ILIKE '%rubric.list.generate.button'           THEN 'Rubric'
            WHEN ue.data:objectId::string ILIKE 'discussions.generate.%'                 THEN 'Discussion'
            WHEN ue.data:objectId::string ILIKE 'journals.generate.%'                    THEN 'Journal'
            WHEN ue.data:objectId::string ILIKE 'learningActivity.generateFlashcards.%'  THEN 'Flashcards'
            WHEN ue.data:objectId::string ILIKE 'generate.question.bank.%'               THEN 'Question bank'
            WHEN ue.data:objectId::string ILIKE 'generate.question.ai.knowledge.check.%' THEN 'Knowledge check'
        END                                                      AS tool,
        CASE
            WHEN ue.data:objectId::string ILIKE '%.add.button'
              OR ue.data:objectId::string = 'rubric.generate.footer.save.button'         THEN 'added'
            WHEN ue.data:objectId::string ILIKE '%.discard-dialog.dialog.confirm.button' THEN 'discarded'
            WHEN ue.data:objectId::string ILIKE '%.cancel'
              OR ue.data:objectId::string ILIKE '%.footer.cancel.button'                 THEN 'cancelled'
            WHEN ue.data:objectId::string ILIKE '%.form.generate'
              OR ue.data:objectId::string = 'rubric.generate.panel.generate'             THEN 'generate'
            ELSE 'other'                                         -- options, preview checkboxes, panel open
        END                                                      AS action
    FROM CDM_TLM.ultra_events ue
    CROSS JOIN params
    WHERE ue.event_time > params.activity_start_date
      AND ue.data:objectId::string ILIKE '%generat%'
),

-- One membership per person per course, live first
memberships AS (
    SELECT pc.person_id, pc.course_id, pc.course_role
    FROM CDM_LMS.person_course pc
    QUALIFY ROW_NUMBER() OVER (PARTITION BY pc.course_id, pc.person_id
                               ORDER BY pc.row_deleted_time DESC NULLS FIRST) = 1
)

SELECT
    crs.course_number                                       AS course_id,
    crs.name                                                AS course_name,
    per.stage['user_id']::text                              AS instructor_user_id,
    per.email                                               AS instructor_email,
    m.course_role                                           AS instructor_course_role,
    e.tool,
    COUNT(DISTINCT e.session_id)                            AS uses,
    COUNT_IF(e.action = 'added')                            AS added,
    COUNT_IF(e.action = 'discarded')                        AS discarded,
    COUNT_IF(e.action = 'cancelled')                        AS cancelled,
    COUNT_IF(e.action = 'generate')                         AS generate_clicks,
    MIN(e.event_time)::DATE                                 AS first_used,
    MAX(e.event_time)::DATE                                 AS last_used

FROM ada_events e
JOIN CDM_LMS.course crs
  ON crs.source_id = e.course_source_id
JOIN CDM_LMS.person per
  ON per.stage['uuid']::text = e.user_uuid        -- ULTRA_EVENTS userId is the person uuid
LEFT JOIN memberships m
  ON m.person_id = per.id
 AND m.course_id = crs.id

WHERE e.tool IS NOT NULL

GROUP BY crs.course_number, crs.name, instructor_user_id, instructor_email, m.course_role, e.tool
ORDER BY crs.course_number, uses DESC;
