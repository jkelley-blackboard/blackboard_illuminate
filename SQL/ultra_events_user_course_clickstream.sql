-- ============================================================
-- Ultra Events: One User's Clickstream in a Course
--
-- Every Ultra interface event (click, page view, panel close, change)
-- one user made in one course over a date range, in order, with the
-- gap since their previous event. Use it to reconstruct what someone
-- did step by step: "did the student open the test?", "what did the
-- instructor click before the item disappeared?".
--
-- Input (edit the params CTE at the top):
--   - user_id        PERSON.STAGE:user_id (the Learn username),
--                    case-insensitive exact match. Required.
--   - course_id      COURSE.COURSE_NUMBER, case-insensitive exact match.
--                    NULL = everything the user did, in any course and
--                    outside courses (Tools, base navigation, profile).
--   - start_date     first day to include, inclusive, in report_tz.
--   - end_date       last day to include, inclusive, in report_tz.
--   - report_tz      zone for the date range and the reported times.
--
-- Output (one row per event, in time order):
--     event_time_local   EVENT_TIME in report_tz, without an offset
--     session_id         DATA:sessionId, the Learn session
--     event_seq          1, 2, 3 ... within the session
--     secs_since_prev    whole seconds since the user's previous event in
--                        the same session (NULL for the first). With
--                        course_id set, events outside the course are
--                        not counted, so a long gap can mean the user
--                        was elsewhere; rerun with course_id NULL to see.
--     event_type         CLICK, PAGE_VIEW, PANEL_CLOSED, CHANGE
--     object_id          DATA:objectId. For a page view, the Ultra route
--                        (/courses/_123_1/outline); for anything else,
--                        the interface element's analytics tag
--                        (course.content.bulkEdit.panelFooter.actions.delete)
--     page_url           DATA:interactionUrl. For a click, the page the
--                        click happened on. For a page view it is often
--                        the page the user came from: use object_id for
--                        where they went. Often carries item, attempt
--                        or user IDs.
--     interaction_ctx    DATA:interactionContext when it holds anything
--                        (mostly empty), for example the content ID of
--                        the item being viewed. It carries over: after
--                        the user leaves an item's page, later events
--                        can still show that item's ID. Trust it only on
--                        events whose page_url is the item's own page.
--     course_id          COURSE.COURSE_NUMBER of the event's course; NULL
--                        outside a course, or when the course is not (yet)
--                        in CDM_LMS
--     client_ip          first address in DATA:ipAddress, the user's
--                        own (public) address. A change mid-session
--                        means the user moved network or VPN.
--     ip_address         DATA:ipAddress as recorded: the client address,
--                        then the CDN edge server(s) the request passed
--                        through, which change from event to event
--     user_agent         DATA:userAgent (browser and OS)
--     event_id           DATA:eventId, unique per event
--
-- Things to know:
--   - Ultra Events is click telemetry, not content. It records that a
--     button was clicked, not what was typed, uploaded or saved, and an
--     action may have been cancelled after the click. See
--     docs/AVA_Reporting_Guide.md, "How AVA reporting works".
--   - Original-course pages and most LTI tool pages fire no Ultra events,
--     so time spent there shows only as a gap.
--   - CDM_TLM.ULTRA_EVENTS refreshes about every 30 minutes; CDM_LMS
--     (PERSON, COURSE) nightly. A user or course created today may not
--     resolve yet. Student Preview users never appear in PERSON, so they
--     cannot be selected by username here.
--   - Joins: DATA:userId = PERSON.STAGE:uuid, and DATA:contextId =
--     '_' || COURSE.SOURCE_ID || '_1'.
--   - EVENT_TIME has whole-second precision, so events in the same
--     second can list out of order (a page view just before the click
--     that opened it).
--   - Large ranges on an active user return thousands of rows. Start
--     with a day or two.
--
-- Author : Jeff Kelley, Principal Solutions Engineer, Blackboard Inc.
-- Date   : 2026-12-13
-- (c) Blackboard Inc. All rights reserved.
-- Provided as-is without support or warranty of any kind.
-- ============================================================

WITH params AS (
    SELECT
        'username'::VARCHAR         AS user_id,      -- Learn username (required)
        NULL::VARCHAR               AS course_id,    -- COURSE_NUMBER; NULL = all courses and outside courses
        '2026-12-07'::DATE          AS start_date,   -- inclusive, in report_tz
        '2026-12-13'::DATE          AS end_date,     -- inclusive, in report_tz
        'America/New_York'::VARCHAR AS report_tz
),

selected_user AS (
    -- The user's telemetry ID. PERSON.STAGE:uuid is the DATA:userId value.
    SELECT per.stage:uuid::string AS user_uuid
    FROM CDM_LMS.PERSON per
    CROSS JOIN params p
    WHERE LOWER(per.stage:user_id::string) = LOWER(p.user_id)
      AND per.row_deleted_time IS NULL
),

selected_course AS (
    -- The course's telemetry context ID, '_<pk1>_1'. No row when course_id is NULL.
    SELECT '_' || crs.source_id || '_1' AS context_id
    FROM CDM_LMS.COURSE crs
    CROSS JOIN params p
    WHERE LOWER(crs.course_number) = LOWER(p.course_id)
      AND crs.row_deleted_time IS NULL
),

events AS (
    SELECT
        ue.event_time,
        ue.event_type,
        ue.data:sessionId::string          AS session_id,
        ue.data:objectId::string           AS object_id,
        ue.data:interactionUrl::string     AS page_url,
        NULLIF(ue.data:interactionContext::string, '{}') AS interaction_ctx,
        ue.data:contextId::string          AS context_id,
        ue.data:ipAddress::string          AS ip_address,
        ue.data:userAgent::string          AS user_agent,
        ue.data:eventId::string            AS event_id,
        CONVERT_TIMEZONE(p.report_tz, ue.event_time) AS event_time_report_tz
    FROM CDM_TLM.ULTRA_EVENTS ue
    CROSS JOIN params p
    INNER JOIN selected_user su
        ON su.user_uuid = ue.data:userId::string
    -- Coarse window on the raw timestamp, one day wider on each side so
    -- no report_tz offset can cut events off; the exact cut is below.
    WHERE ue.event_time >= DATEADD(day, -1, p.start_date)
      AND ue.event_time <  DATEADD(day,  2, p.end_date)
      AND CONVERT_TIMEZONE(p.report_tz, ue.event_time)::DATE BETWEEN p.start_date AND p.end_date
      AND (p.course_id IS NULL
           OR ue.data:contextId::string IN (SELECT context_id FROM selected_course))
)

SELECT
    ev.event_time_report_tz::TIMESTAMP_NTZ   AS event_time_local,
    ev.session_id,
    ROW_NUMBER() OVER (PARTITION BY ev.session_id
                       ORDER BY ev.event_time, ev.event_id) AS event_seq,
    DATEDIFF(second,                         -- EVENT_TIME has whole-second precision
             LAG(ev.event_time) OVER (PARTITION BY ev.session_id
                                      ORDER BY ev.event_time, ev.event_id),
             ev.event_time)           AS secs_since_prev,
    ev.event_type,
    ev.object_id,
    ev.page_url,
    ev.interaction_ctx,
    crs.course_number                        AS course_id,
    TRIM(SPLIT_PART(ev.ip_address, ',', 1))  AS client_ip,
    ev.ip_address,
    ev.user_agent,
    ev.event_id
FROM events ev
LEFT JOIN CDM_LMS.COURSE crs                 -- LEFT: outside-course events and courses not yet in CDM_LMS
    ON '_' || crs.source_id || '_1' = ev.context_id
   AND crs.row_deleted_time IS NULL
ORDER BY
    ev.event_time,
    ev.event_id;
