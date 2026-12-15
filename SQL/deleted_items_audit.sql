/******************************************************************************
 * TITLE:        Course Item Deletion Audit Query
 * AUTHOR:       Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
 *               jeff.kelley@blackboard.com
 * DATE:         2026-02-20
 * RIGHTS:       (c) Blackboard Inc. All rights reserved.
 * WARRANTY:     This script is provided "AS IS" with no warranties, express
 *               or implied. Use at your own risk.
 * SUPPORT:      No support is provided. This script is unsupported and may
 *               require modification to suit your environment.
 * PURPOSE:      Retrieves course items and their deletion dates from the LMS
 *               database. Useful for auditing deleted content, identifying
 *               who created removed items, and tracking modification history.
 *               Filters are available for course ID and user ID.
 * UPDATED:      2026-12-15 -- moved the course and creator filters into a
 *               params CTE
 ******************************************************************************/

WITH params AS (
    SELECT
        '%'::VARCHAR  AS course_id_pattern,    -- course ID LIKE pattern, e.g. 'CS101-%'
        NULL::VARCHAR AS creator_id_pattern    -- creator user ID LIKE pattern, e.g. '%jsmith%'; NULL = any creator,
                                               --   including items with no recorded creator
)

SELECT
    cr.course_number       AS bb_course_id,       -- Blackboard course identifier
    pr.stage:user_id::text AS created_by,          -- User ID of the item creator (from JSON stage field)
    ci.name                AS item_name,           -- Display name of the course item
    ci.item_type,                                  -- Type/category of the course item
    ci.created_time,                               -- Timestamp when the item was originally created
    ci.modified_time,                              -- Timestamp of the last modification
    DATE(ci.row_deleted_time) - 1 AS day_deleted   -- Deletion date (adjusted back 1 day to reflect true deletion date)
FROM CDM_LMS.course_item ci
    JOIN      CDM_LMS.course  cr ON cr.id = ci.course_id   -- Link item to its parent course
    LEFT JOIN CDM_LMS.person  pr ON pr.id = ci.person_id   -- Left join to retain items with no associated user
    CROSS JOIN params
WHERE cr.course_number LIKE params.course_id_pattern
    AND (params.creator_id_pattern IS NULL OR pr.stage:user_id::text LIKE params.creator_id_pattern)
