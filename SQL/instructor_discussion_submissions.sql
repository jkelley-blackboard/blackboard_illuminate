/* 
===============================================================================
Instructor Discussion Forum Submissions

Description:
Returns instructor discussion forum submissions for a specific course 
and date range.

Filters:
  • COURSE.COURSE_NUMBER = {course_number}
  • SUBMISSION.ITEM_TYPE = 'DISCUSSION_FORUM'
  • SUBMISSION.SUBMITTED_TIME between {start_date} and {end_date}
  • PERSON_COURSE.ACT_AS_INSTRUCTOR_IND = TRUE (Instructor, or any custom
    role set to act as an instructor)
  • No deleted rows: the submission, enrollment, course and course item must
    all have ROW_DELETED_TIME IS NULL. A course ID can belong to both a live
    course and a deleted copy, so this also keeps posts from the deleted copy out.

Surfaces:
  • Blackboard username (PERSON.STAGE:user_id)
  • Course number
  • Course item name
  • Submission name
  • Submission timestamp
  • Submission size
  • Parameter start/end dates (for validation in result set)

Replace placeholders:
  {start_date}
  {end_date}
  {course_number}

Author : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
         jeff.kelley@blackboard.com
Date   : 2026-03-03
Updated: 2026-12-15 -- exclude deleted submissions, enrollments, courses and
         course items; select instructors by ACT_AS_INSTRUCTOR_IND instead of
         COURSE_ROLE = 'I'
(c) Blackboard Inc. All rights reserved.
Provided as-is without support or warranty of any kind.
===============================================================================
*/

WITH parameters AS (
    SELECT 
        TO_TIMESTAMP('{start_date}') AS start_date,
        TO_TIMESTAMP('{end_date}')   AS end_date,
        '{course_number}'            AS course_number
)

SELECT
    p.stage:user_id::string        AS username,
    c.course_number,
    params.start_date,
    params.end_date,
    ci.name                        AS item_name,
    s.name                         AS submission_name,
    s.submitted_time,
    s.submission_size
FROM CDM_LMS.SUBMISSION s
INNER JOIN CDM_LMS.PERSON_COURSE pc
    ON pc.id = s.person_course_id
INNER JOIN CDM_LMS.PERSON p
    ON p.id = pc.person_id
INNER JOIN CDM_LMS.COURSE c
    ON c.id = pc.course_id
INNER JOIN CDM_LMS.COURSE_ITEM ci
    ON ci.id = s.course_item_id
CROSS JOIN parameters params
WHERE pc.act_as_instructor_ind = TRUE
  AND s.item_type = 'DISCUSSION_FORUM'
  AND s.row_deleted_time IS NULL    -- no deleted submissions
  AND pc.row_deleted_time IS NULL   -- no deleted enrollments
  AND c.row_deleted_time IS NULL    -- no deleted courses (or deleted copies)
  AND ci.row_deleted_time IS NULL   -- no deleted forums
  AND c.course_number = params.course_number
  AND s.submitted_time 
        BETWEEN params.start_date AND params.end_date
ORDER BY s.submitted_time DESC;