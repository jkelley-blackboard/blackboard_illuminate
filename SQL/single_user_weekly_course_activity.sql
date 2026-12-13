-- ============================================================
-- Single User Weekly Course Activity
--
-- One row per course per week for one user: time in the course,
-- interactions, and first and last access that week. Use it to check
-- what a user did in their courses recently, for example to confirm a
-- reported login or answer "was this student in the course this week?".
--
-- Input (edit the params CTE at the top; NULL means "no filter"):
--   - user_id               PERSON.STAGE:user_id (the Learn username),
--                           case-insensitive exact match. Set this; NULL
--                           reports every user and can be large.
--   - activity_start        earliest FIRST_ACCESSED_TIME to count. The
--                           default is the start of the current week.
--   - activity_end          FIRST_ACCESSED_TIME before this is counted;
--                           NULL = up to now.
--   - term_name             TERM.NAME, case-insensitive exact match.
--   - course_number_pattern COURSE.COURSE_NUMBER, case-insensitive LIKE
--                           pattern, for example '%BIO101%'.
--   Filters combine with AND.
--
-- Population:
--   - Every course role (student, instructor, TA and so on); course_role
--     shows which.
--   - Non-deleted memberships, users and courses. Disabled ones are
--     included, so activity from before a membership was disabled still
--     shows.
--   - Only course activity counts: logins and activity outside courses
--     are not in COURSE_ACTIVITY.
--
-- Output (one row per user, course and week with activity, sorted by
-- user, course ID, then week):
--     bb_user_id              Learn username, PERSON.STAGE:user_id
--     bb_course_id            COURSE.COURSE_NUMBER
--     course_name             COURSE.NAME
--     course_role             PERSON_COURSE.COURSE_ROLE (S, I, ...)
--     week_start              start of the week (DATE_TRUNC('WEEK');
--                             Monday unless the account's WEEK_START
--                             parameter says otherwise)
--     total_duration_minutes  DURATION_SUM is seconds, divided by 60 and
--                             rounded to whole minutes
--     total_interactions      sum of INTERACTION_CNT (clicks)
--     first_access            earliest FIRST_ACCESSED_TIME that week
--     last_access             latest LAST_ACCESSED_TIME that week
--   A week is assigned by FIRST_ACCESSED_TIME, so a stretch of activity
--   that crosses midnight Sunday counts in the week it started.
--
-- Timestamps are TIMESTAMP_LTZ and display, and are cut into weeks, in
-- the session time zone (America/Los_Angeles on AWS US West accounts).
--
-- Author : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
--          jeff.kelley@blackboard.com
-- Date   : 2025-11-18 (params and enrollments CTEs, 2026-12-13)
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        'jkelley'::VARCHAR                                    AS user_id,                -- Learn username; NULL = all users
        DATE_TRUNC('WEEK', CURRENT_DATE)::TIMESTAMP_LTZ       AS activity_start,         -- NULL = all history
        NULL::TIMESTAMP_LTZ                                   AS activity_end,           -- NULL = up to now
        NULL::VARCHAR                                         AS term_name,              -- NULL = all terms
        NULL::VARCHAR                                         AS course_number_pattern   -- e.g. '%BIO101%'; NULL = all courses
),

enrollments AS (
    -- The selected memberships: params applied here once, so the weekly
    -- rollup below reads only these users' course activity.
    SELECT
        pc.id                       AS person_course_id,
        pc.course_role,
        per.stage:user_id::string   AS bb_user_id,
        crs.course_number           AS bb_course_id,
        crs.name                    AS course_name
    FROM CDM_LMS.PERSON_COURSE pc
    INNER JOIN CDM_LMS.PERSON per
        ON per.id = pc.person_id
    INNER JOIN CDM_LMS.COURSE crs
        ON crs.id = pc.course_id
    LEFT JOIN CDM_LMS.TERM trm
        ON trm.id = crs.term_id
    CROSS JOIN params p
    WHERE pc.row_deleted_time IS NULL
      AND per.row_deleted_time IS NULL
      AND crs.row_deleted_time IS NULL
      AND (p.user_id IS NULL OR LOWER(per.stage:user_id::string) = LOWER(p.user_id))
      AND (p.term_name IS NULL OR LOWER(trm.name) = LOWER(p.term_name))
      AND (p.course_number_pattern IS NULL OR crs.course_number ILIKE p.course_number_pattern)
),

weekly_activity AS (
    -- Course activity per membership per week, inside the activity window
    SELECT
        ca.person_course_id,
        DATE_TRUNC('WEEK', ca.first_accessed_time) AS week_start,
        ROUND(SUM(ca.duration_sum) / 60, 0)        AS total_duration_minutes,  -- seconds to minutes
        SUM(ca.interaction_cnt)                    AS total_interactions,
        MIN(ca.first_accessed_time)                AS first_access,
        MAX(ca.last_accessed_time)                 AS last_access
    FROM CDM_LMS.COURSE_ACTIVITY ca
    INNER JOIN enrollments e
        ON e.person_course_id = ca.person_course_id
    CROSS JOIN params p
    WHERE ca.row_deleted_time IS NULL
      AND (p.activity_start IS NULL OR ca.first_accessed_time >= p.activity_start)
      AND (p.activity_end   IS NULL OR ca.first_accessed_time <  p.activity_end)
    GROUP BY
        ca.person_course_id,
        DATE_TRUNC('WEEK', ca.first_accessed_time)
)

SELECT
    e.bb_user_id,
    e.bb_course_id,
    e.course_name,
    e.course_role,
    wa.week_start,
    wa.total_duration_minutes,
    wa.total_interactions,
    wa.first_access,
    wa.last_access
FROM weekly_activity wa
INNER JOIN enrollments e
    ON e.person_course_id = wa.person_course_id
ORDER BY
    e.bb_user_id,
    e.bb_course_id,
    wa.week_start;
