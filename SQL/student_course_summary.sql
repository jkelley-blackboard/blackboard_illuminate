-- ============================================================
-- Student Course Summary
-- Revised from https://github.com/blackboard/BBDN-BlackboardData-Queries/tree/master/student-course-summary
--
-- One row per student enrollment, with course access, submission and
-- final grade figures. Use it to spot students who have not engaged
-- with a course, or to summarize one student across their courses.
--
-- Input (edit the params CTE at the top; NULL means "no filter"):
--   - term_name             TERM.NAME, case-insensitive exact match,
--                           for example '2025 Fall'.
--   - course_number_pattern COURSE.COURSE_NUMBER, case-insensitive LIKE
--                           pattern, for example '%BIO101%'.
--   - user_id               PERSON.STAGE:user_id (the Learn username),
--                           case-insensitive exact match.
--   Filters combine with AND. Leave all three NULL to report every
--   student enrollment on the tenant (can be large).
--
-- Population:
--   - Students only, via PERSON_COURSE.STUDENT_IND (role S without
--     Student Preview users). The source query used COURSE_ROLE = 'S',
--     which kept preview users.
--   - Enabled, non-deleted enrollments, users and courses only.
--   - Courses with no term are included only when term_name is NULL.
--
-- Output (one row per student per course, sorted by course start date,
-- course ID, then student name):
--   Course context
--     term                   TERM.NAME (NULL if the course has no term)
--     course_id              COURSE.COURSE_NUMBER
--     course_name            COURSE.NAME
--     external_course_id     SIS key, COURSE.STAGE:batch_uid
--     start_date, end_date   course start and end dates
--   Student context
--     student_user_id        Learn username, PERSON.STAGE:user_id
--     student_id             institutional student ID, PERSON.STAGE:student_id
--     student_external_id    SIS key, PERSON.STAGE:batch_uid
--     student_name           first name + last name
--     student_email          PERSON.EMAIL
--   Activity (all history, no date window)
--     course_access_count    COURSE_ACTIVITY records (stretches of course
--                            activity), 0 if none
--     course_access_minutes  total time in the course; DURATION_SUM is
--                            seconds, divided by 60; 0 if none
--     course_interactions    sum of INTERACTION_CNT (clicks), 0 if none
--     first_course_access    earliest FIRST_ACCESSED_TIME, NULL if none
--     last_course_access     latest LAST_ACCESSED_TIME, NULL if none
--     submission_count       SUBMISSION records, 0 if none
--     last_submission        latest SUBMITTED_TIME, NULL if none
--   Grade
--     total_grade_column     name of the gradebook column marked as the
--                            final grade (FINAL_GRADE_IND), NULL if none
--     total_grade            NORMALIZED_SCORE on that column, 0 to 1,
--                            rounded to 3 places. 0 when there is no
--                            final grade column or no grade yet: check
--                            total_grade_column to tell them apart.
--
-- Timestamps are TIMESTAMP_LTZ and display in the session time zone.
--
-- Author : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--          jeff.kelley@blackboard.com
-- Date   : 2025-10-16 (params and enrollments CTEs, 2026-12-13)
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        '2025 Fall'::VARCHAR AS term_name,              -- NULL = all terms
        NULL::VARCHAR        AS course_number_pattern,  -- e.g. '%BIO101%'; NULL = all courses
        NULL::VARCHAR        AS user_id                 -- Learn username; NULL = all students
),

enrollments AS (
    -- The selected student enrollments: params applied here once, so the
    -- summary CTEs below aggregate only these memberships.
    SELECT
        lpc.id AS person_course_id,
        lp.id  AS person_id,
        lc.id  AS course_id,
        lt.name AS term
    FROM CDM_LMS.PERSON_COURSE lpc
    INNER JOIN CDM_LMS.PERSON lp
        ON lp.id = lpc.person_id
    INNER JOIN CDM_LMS.COURSE lc
        ON lc.id = lpc.course_id
    LEFT JOIN CDM_LMS.TERM lt
        ON lt.id = lc.term_id
    CROSS JOIN params p
    WHERE lpc.student_ind                               -- students, no Student Preview
      AND lpc.enabled_ind
      AND lp.enabled_ind
      AND lc.enabled_ind
      AND lpc.row_deleted_time IS NULL
      AND lp.row_deleted_time IS NULL
      AND lc.row_deleted_time IS NULL
      AND (p.term_name IS NULL OR LOWER(lt.name) = LOWER(p.term_name))
      AND (p.course_number_pattern IS NULL OR lc.course_number ILIKE p.course_number_pattern)
      AND (p.user_id IS NULL OR LOWER(lp.stage:user_id::string) = LOWER(p.user_id))
),

course_activity_summary AS (
    -- Course access per enrollment
    SELECT
        ca.person_course_id,
        COUNT(DISTINCT ca.id)          AS course_access_count,    -- activity records
        SUM(ca.duration_sum) / 60      AS course_access_minutes,  -- seconds to minutes
        SUM(ca.interaction_cnt)        AS course_interactions,    -- clicks / interactions
        MIN(ca.first_accessed_time)    AS first_course_access,
        MAX(ca.last_accessed_time)     AS last_course_access
    FROM CDM_LMS.COURSE_ACTIVITY ca
    INNER JOIN enrollments e
        ON e.person_course_id = ca.person_course_id
    WHERE ca.row_deleted_time IS NULL
    GROUP BY ca.person_course_id
),

submission_summary AS (
    -- Submissions per enrollment
    SELECT
        s.person_course_id,
        COUNT(DISTINCT s.id)  AS submission_count,
        MAX(s.submitted_time) AS last_submission
    FROM CDM_LMS.SUBMISSION s
    INNER JOIN enrollments e
        ON e.person_course_id = s.person_course_id
    WHERE s.row_deleted_time IS NULL
    GROUP BY s.person_course_id
),

grade_summary AS (
    -- Grade on the column marked as the final grade, if any
    SELECT
        lg.person_course_id,
        lgb.name            AS total_grade_column,
        lg.normalized_score AS total_grade                 -- 0 to 1
    FROM CDM_LMS.GRADE lg
    INNER JOIN CDM_LMS.GRADEBOOK lgb
        ON lg.gradebook_id = lgb.id
    INNER JOIN enrollments e
        ON e.person_course_id = lg.person_course_id
    WHERE lgb.final_grade_ind = 1
      AND lg.row_deleted_time IS NULL
)

SELECT
    -- ===== COURSE CONTEXT =====
    e.term,
    lc.course_number                   AS course_id,
    lc.name                            AS course_name,
    lc.stage:batch_uid::string         AS external_course_id,
    lc.start_date,
    lc.end_date,

    -- ===== STUDENT CONTEXT =====
    lp.stage:user_id::string           AS student_user_id,
    lp.stage:student_id::string        AS student_id,
    lp.stage:batch_uid::string         AS student_external_id,
    CONCAT(lp.first_name, ' ', lp.last_name) AS student_name,
    lp.email                           AS student_email,

    -- ===== ACTIVITY METRICS =====
    COALESCE(lca.course_access_count, 0)   AS course_access_count,
    COALESCE(lca.course_access_minutes, 0) AS course_access_minutes,
    COALESCE(lca.course_interactions, 0)   AS course_interactions,
    lca.first_course_access,
    lca.last_course_access,
    COALESCE(ls.submission_count, 0)       AS submission_count,
    ls.last_submission,

    -- ===== GRADE =====
    gr.total_grade_column,
    ROUND(COALESCE(gr.total_grade, 0), 3)  AS total_grade

FROM enrollments e
INNER JOIN CDM_LMS.PERSON lp
    ON lp.id = e.person_id
INNER JOIN CDM_LMS.COURSE lc
    ON lc.id = e.course_id
LEFT JOIN course_activity_summary lca
    ON lca.person_course_id = e.person_course_id
LEFT JOIN submission_summary ls
    ON ls.person_course_id = e.person_course_id
LEFT JOIN grade_summary gr
    ON gr.person_course_id = e.person_course_id

-- ===== ACTIVITY LEVEL CRITERIA (optional) =====
-- Uncomment to keep only students with no engagement.
--WHERE COALESCE(lca.course_access_count, 0) = 0
--  AND COALESCE(ls.submission_count, 0) = 0
--  AND (gr.total_grade IS NULL OR gr.total_grade = 0)

ORDER BY
    lc.start_date,
    lc.course_number,
    student_name;
