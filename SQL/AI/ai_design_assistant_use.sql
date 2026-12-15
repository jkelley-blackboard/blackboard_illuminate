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
-- ai_items_created (course structure and test questions only): the AI items
-- the adds put in the course, from CDM_LMS.COURSE_ITEM rows with
-- AI_STATUS = 'Y' (LEARNING_MODULE for course structure, TEST_QUESTION for
-- test questions). No column links an item to the click, so items are matched
-- by time: an item of the tool's type created in the same course within
-- item_window_secs of an add or discard is credited to the nearest such click,
-- and only items credited to adds are counted. On demo (2026-12-13) items
-- landed within 8 seconds of the add (one at 65 s), and the matched items were
-- 94% (course structure) and 88% (test questions) of all AI items of that
-- type in those courses. Two adds seconds apart in one course can trade items
-- between them, which moves counts between rows but not the total. Items
-- deleted later still count: they were created. Other tools show NULL: an add
-- there creates one item (rubrics, discussions), so added already says it, or
-- the match is unreliable (assessments, journals, AI Conversation, question
-- banks).
--
-- What this can't show: what was generated, which preview items were kept
-- (the preview checkboxes log a change with no value), or whether added
-- content was edited or published afterward. No prompt or AI output is in
-- Illuminate. Apart from ai_items_created, counts are batches, not items.
--
-- People: every person whose click joins to a membership in the course is
-- included, with their course role. Clicks from people with no membership in
-- the course (for example a system administrator) show a NULL role.
--
-- Author  : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--           jeff.kelley@blackboard.com
-- Date    : 2026-12-13
-- Updated : 2026-12-13 -- added ai_items_created for course structure and
--           test questions
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        '2025-08-01'::DATE AS activity_start_date,  -- edit to change the reporting window
        120                AS item_window_secs      -- max seconds between an add and the items it created
),

ada_events AS (
    SELECT
        ue.data:eventId::string                                  AS event_id,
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
),

-- Add and discard clicks for the tools that get an item count, with the
-- COURSE_ITEM type each one creates
item_clicks AS (
    SELECT
        e.event_id,
        e.action,
        e.event_time::TIMESTAMP_NTZ                             AS event_time,
        crs.id                                                  AS course_id,
        IFF(e.tool = 'Course structure', 'LEARNING_MODULE', 'TEST_QUESTION') AS item_type
    FROM ada_events e
    JOIN CDM_LMS.course crs
      ON crs.source_id = e.course_source_id
    WHERE e.tool IN ('Course structure', 'Test questions')
      AND e.action IN ('added', 'discarded')
),

-- Each AI item in those courses, credited to its nearest add or discard of
-- the matching tool within item_window_secs
credited_items AS (
    SELECT
        ci.id                                                   AS item_id,
        c.event_id
    FROM CDM_LMS.course_item ci
    CROSS JOIN params
    JOIN item_clicks c
      ON c.course_id = ci.course_id
     AND c.item_type = ci.item_type
     AND ci.created_time::TIMESTAMP_NTZ
             BETWEEN DATEADD(second, -params.item_window_secs, c.event_time)
                 AND DATEADD(second,  params.item_window_secs, c.event_time)
    WHERE ci.ai_status = 'Y'
      AND ci.item_type IN ('LEARNING_MODULE', 'TEST_QUESTION')
      AND ci.created_time >= params.activity_start_date
    QUALIFY ROW_NUMBER() OVER (
                PARTITION BY ci.id
                ORDER BY ABS(DATEDIFF(second, c.event_time, ci.created_time::TIMESTAMP_NTZ)),
                         c.event_id) = 1
),

items_per_click AS (
    SELECT event_id, COUNT(*) AS items
    FROM credited_items
    GROUP BY event_id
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
    IFF(e.tool IN ('Course structure', 'Test questions'),
        COALESCE(SUM(IFF(e.action = 'added', ipc.items, 0)), 0),
        NULL)                                               AS ai_items_created,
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
LEFT JOIN items_per_click ipc
  ON ipc.event_id = e.event_id

WHERE e.tool IS NOT NULL

GROUP BY crs.course_number, crs.name, instructor_user_id, instructor_email, m.course_role, e.tool
ORDER BY crs.course_number, uses DESC;
