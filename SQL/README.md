# SQL

Snowflake SQL queries against Blackboard Illuminate CDM data (`CDM_LMS`, `CDM_TLM`, etc.). Most files are written as editable examples — hardcoded filters, `{placeholder}` parameters, or a `params`/`Params` CTE near the top are meant to be adjusted for your own course, term, or date range before running.

See [AI/](AI/README.md) for AVA, AI Conversation and AI Design Assistant reporting, [Data_Monitoring/](Data_Monitoring/README.md) for CDM insert-freshness monitoring queries, and [Snapshot_Equivalents/](Snapshot_Equivalents/README.md) for Snapshot-SIS-style extracts built from Illuminate data.

To see when a query last changed, check its `Date`/`Updated` header or the repository's commit history.

## Activity & Participation

| File | Description |
|---|---|
| `basic_login_activity.sql` | Simplest starting point: a user's last system-wide login, from `SESSION_ACTIVITY`. |
| `basic_course_activity.sql` | Simplest starting point: one user's time and interactions in one course, from `COURSE_ACTIVITY`. |
| `basic_user_activity_summary.sql` | Combines the two above into a minimal per-course roster with login + activity totals. See `multi_course_user_participation.sql` or `student_course_summary.sql` for more complete versions. |
| `single_user_weekly_course_activity.sql` | One user's weekly course access minutes and interactions across all their courses, for the current week. |
| `unique_instructors_by_term.sql` | One row per unique active instructor for a given term (deduped across their courses), with external IDs and email. |
| `instructor_course_activity_summary.sql` | Per instructor/course/term access count, minutes, interactions, and first/last access dates. |
| `course_org_activity_check.sql` | Flags Classic/Original courses and organizations still seeing activity, to help prioritize Ultra migration outreach. Lookback window and activity-tier thresholds are tunable via a `Params` CTE. |
| `student_engagement_by_term.sql` | Per student enrollment in the selected terms: active days, last course access, total minutes, and discussion post count (Original and Ultra). Terms are selected by `TERM.NAME`, since Illuminate's TERM has no external term key. Counts days in a set time zone (default Eastern), not the session's. |
| `student_course_summary.sql` | Per-student, per-course summary combining access activity, submission counts, and grade summary. Adapted from the community `BBDN-BlackboardData-Queries/student-course-summary` script. |
| `multi_course_user_participation.sql` | Extended version of Blackboard's "User Participation Report" — per enrollment, combines test/discussion submission counts, system-wide last login, and course access/duration/interaction stats. Filters live in a `params` CTE at the top. |

## Grading & Gradebook

| File | Description |
|---|---|
| `term_grade_stats_v1.sql` | **Deprecated.** Use `term_grade_stats.sql` instead. Kept for reference. Per-course grade metrics for a term: student counts, gradebook item counts, final-grade stats (max/min/avg/IQR), and instructor selection logic. |
| `term_grade_stats.sql` | Preferred over the file above — same report, with stricter roster filtering (excludes disabled, deleted, and preview-user enrollments). |
| `instructor_gradebook_use_by_term.sql` | Per-instructor/course gradebook usage for a term: item and grade counts, Original-course grading time/interactions, and an Ultra-compatible proxy (`inst_grades_modified`/`inst_last_graded`, via `grade.modifier_person_id`) that works even where Ultra's activity tracking doesn't. |
| `gradecenter_use.sql` | **Deprecated** — `inst_minutes_grading`/`inst_grading_interactions` only track Original courses; Ultra always reads 0 there (see header). Superseded by `instructor_gradebook_use_by_term.sql` for any course population that may include Ultra. Kept live for its `crs_student_cnt` column and ad-hoc course-number-pattern scoping, neither of which the newer file has. |
| `gradebook_extractor.sql` | Extracts gradebook column definitions and student roster/grade data for courses matching a batch_uid pattern. |
| `item_extractor.sql` | For every enrollment in selected courses, extracts grade performance (percent, attempts, last attempt date) for one specific gradebook item matched by name. Filters live in a `params` CTE at the top. |
| `rubric_cell_level_results.sql` | One row per student attempt per rubric criterion cell (score, criterion name, gradebook column context). |

## Submissions & Course Content

| File | Description |
|---|---|
| `instructor_discussion_submissions.sql` | Instructor discussion-forum submissions for a specific course and date range. Parameterized with `{course_number}`, `{start_date}`, `{end_date}`. |
| `deleted_items_audit.sql` | Course item deletion audit — deleted items with creator, item type, timestamps, and deletion date. |
| `cte_for_merged_enrollments.sql` | Reusable CTE that maps a student's enrollment in a merged/child course shell back to their parent-course enrollment. |
| `ally_instructor_fixes_by_course_user.sql` | Ally accessibility fixes made through the Instructor Feedback panel, aggregated by course and user, with fix counts, score-change stats, and a `report_open_count` column (course Accessibility Report opens — attached to existing fix rows, not a separate grain). Header includes caveats on ambiguous user ID formats worth reading before trusting results. See the [Ally Events Guide](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/docs/Ally_Events_Guide.md) for the full `event_type`/`DATA` catalog this query draws from. |
| `collaborate_recording_report.sql` | Collaborate recording metadata (name, link, duration, size, download/playback counts) in a format matching Blackboard's own Recording Report, for use with companion download/delete scripts. |

## Institution Hierarchy & Integrations

| File | Description |
|---|---|
| `course_hierarchy_export_for_jenzabar.sql` | Course-to-hierarchy export for Jenzabar: each course's visible Course ID, name, and the external key of its primary institution hierarchy node. See `snapshot_course_association.sql` for the full (non-primary-only) association list. |

## Ultra Events

AI and AVA queries, most of which also read Ultra Events, are in [AI/](AI/README.md).

| File | Description |
|---|---|
| `ultra_activity_audit_example_course_convert.sql` | Example template for auditing a specific Ultra Events analytics tag — as written, who clicked "Convert to Ultra" in a course. |
| `ultra_events_user_course_clickstream.sql` | One user's Ultra Events in one course (or everywhere) over a date range, event by event: page views and clicks in order, with session, seconds since the previous event, page URL and IP address. Input is username, course ID and date range. |
| `ultra_activity_audit_example_item_delete.sql` | Companion to `deleted_items_audit.sql` — that query only shows who *created* a deleted item, not who deleted it. Aggregates Ultra Events delete-confirmation clicks (single-item or bulk-edit) by course/day to surface candidate deleters per item; header explains why the telemetry can't be joined at item-level precision and how to read multiple-candidate results. |

## Conventions

These keep the queries easy to find, adapt and check. Follow them when you add or change a query.

### File names

| Rule | Example |
|---|---|
| Lowercase `snake_case`, ending in `.sql`. No spaces, hyphens or capitals. | `student_engagement_by_term.sql` |
| No dates in the name. The date goes in the file header, as `Date`, and each later change as an `Updated` line. | `-- Date   : 2026-03-03` |
| Name the result, not the technique: what the query returns, and its scope where it helps. | `instructor_gradebook_use_by_term.sql` |
| A newer version takes the plain name. An older version that is kept gets a `_v1` (`_v2`, ...) suffix and a deprecation note in its header and in the table above. | `term_grade_stats.sql`, `term_grade_stats_v1.sql` |
| Put a query in a subfolder only when it belongs to a group with its own README (`AI/`, `Data_Monitoring/`, `Snapshot_Equivalents/`). | `AI/ava_playground_use.sql` |

### Settings in a params CTE

Put every value a reader is expected to change (terms, courses, users, dates, switches) in a one-row CTE named `params`, first in the `WITH` list, so the query runs as-is in a Snowflake worksheet and its settings sit in one place.

```sql
WITH params AS (
    SELECT
        '2026 Spring%'::VARCHAR        AS term_name_pattern,  -- TERM.NAME LIKE pattern
        '2026-01-01'::TIMESTAMP_LTZ    AS activity_start,     -- start of the reporting window
        NULL::VARCHAR                  AS user_id_pattern,    -- NULL = all users
        TRUE                           AS final_grades_only   -- FALSE = every gradebook item
),
...
SELECT ...
FROM CDM_LMS.COURSE c
CROSS JOIN params
WHERE c.row_deleted_time IS NULL
  AND (params.user_id_pattern IS NULL OR p.stage:user_id::string LIKE params.user_id_pattern)
```

| Rule | Detail |
|---|---|
| One column per setting | Cast each value to its type (`::VARCHAR`, `::DATE`, `::TIMESTAMP_LTZ`) and end the line with a comment saying what it does and, where useful, an example. |
| Name by meaning | `_pattern` for a `LIKE` pattern, `_start`/`_end` or `_after`/`_before` for a window, a plain name for a single value, a yes/no name for a switch (`final_grades_only`). |
| Optional filters | Use `NULL` for "no filter", say so in the comment, and test it with `(params.x IS NULL OR ...)`. |
| Lists of values | Put a list (several terms, for example) in its own `VALUES` CTE next to `params`, as `student_engagement_by_term.sql` does. |
| Joining | Bring the settings in with `CROSS JOIN params` in each CTE or `SELECT` that uses them, and refer to them as `params.<name>`. |
| Defaults | Defaults are examples. Choose values that show the query working, and never a real institution's course, user or term names. |

Two kinds of query have no `params` CTE on purpose: the `basic_*` starter queries, which stay as short as possible, and extracts with nothing to adjust, such as the Snapshot queries. `instructor_discussion_submissions.sql` still uses `{placeholder}` values; for new queries, use a `params` CTE instead. To fill placeholders from the command line, see `run_sql.py --param` in [scripts/README.md](../scripts/README.md).

Before you commit, check that every query still compiles with `python scripts/run_sql.py --check SQL`.

## Renamed files

On 2026-12-15 every query file was renamed to lowercase `snake_case`, with the date removed from the name (each file's header still carries its date). If an old link no longer works, find the new name here.

| Old name | New name |
|---|---|
| `AI/AI_Conversation_Use_By_Assessment.sql` | `AI/ai_conversation_use_by_assessment.sql` |
| `AI/AI_Conversation_Use_Counter.sql` | `AI/ai_conversation_use_counter.sql` |
| `AI/AI_Conversations.sql` | `AI/ai_conversations.sql` |
| `AI/AI_Design_Assistant_Use.sql` | `AI/ai_design_assistant_use.sql` |
| `AI/AVA_Grading_Feedback_Use.sql` | `AI/ava_grading_feedback_use.sql` |
| `AI/AVA_Playground_Use.sql` | `AI/ava_playground_use.sql` |
| `CTE_for_merged_enrollments.sql` | `cte_for_merged_enrollments.sql` |
| `Item_extractor_20230221.sql` | `item_extractor.sql` |
| `MultiCourseUserParticipation_20260424.sql` | `multi_course_user_participation.sql` |
| `Snapshot_Equivalents/SNAPSHOT_course_association.sql` | `Snapshot_Equivalents/snapshot_course_association.sql` |
| `Snapshot_Equivalents/SNAPSHOT_courses.sql` | `Snapshot_Equivalents/snapshot_courses.sql` |
| `Snapshot_Equivalents/SNAPSHOT_enrollments.sql` | `Snapshot_Equivalents/snapshot_enrollments.sql` |
| `Snapshot_Equivalents/SNAPSHOT_ih-nodes.sql` | `Snapshot_Equivalents/snapshot_ih_nodes.sql` |
| `Snapshot_Equivalents/SNAPSHOT_users.sql` | `Snapshot_Equivalents/snapshot_users.sql` |
| `Term_Grade_Stats_20260202_v2.sql` | `term_grade_stats.sql` |
| `Term_Grade_Stats_20260202.sql` (deprecated) | `term_grade_stats_v1.sql` |
| `collaborate_recording_report_20220908.sql` | `collaborate_recording_report.sql` |
| `gradebook_extractor_20251219.sql` | `gradebook_extractor.sql` |
| `gradecenter_use_20230317.sql` | `gradecenter_use.sql` |
| `rubric-cell level results_20260424.sql` | `rubric_cell_level_results.sql` |
| `ultra_activity_audit_example_courseConvert.sql` | `ultra_activity_audit_example_course_convert.sql` |
| `ultra_activity_audit_example_itemDelete.sql` | `ultra_activity_audit_example_item_delete.sql` |

---

Provided as-is, without support or warranty. See the repository [LICENSE](../LICENSE).
