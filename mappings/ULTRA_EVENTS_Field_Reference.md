# ULTRA_EVENTS Table: Field Reference

> `CDM_TLM.ULTRA_EVENTS` records clicks, page views and other interactions in the Ultra interface. It has five columns; nearly everything useful sits in the `DATA` object, so this reference covers both.
>
> **Grain:** One row per interface event (a click, a page view, a panel closing or a setting change).
> **Source:** Ultra interface telemetry (`CDM_TLM`), refreshed every 30 minutes rather than in the nightly `CDM_LMS` load. See [Best Practices & Data Notes](../docs/best-practices.md).
>
> The descriptions and observations here come from profiling a sample Illuminate instance (December 2026), not from the Illuminate Data Dictionary, which doesn't describe the keys inside `DATA`. Keys and values change when the Ultra interface changes. Check them against your own instance before you rely on them.

## Columns

- **UUID**: Row key, in the form `LEARN_ULTRA_<uuid>`. Use it to identify a row, but see [Duplicate rows](#notes) for older data.
- **EVENT_TIME** (`TIMESTAMP_LTZ`): When the event happened. Always equal to `DATA:date`.
- **EVENT_TYPE**: `CLICK`, `PAGE_VIEW`, `PANEL_CLOSED` or `CHANGE`. Clicks are the majority of rows, then page views.
- **DATA** (`OBJECT`): The event payload. Read its keys with `DATA:<key>::string` (see the sections below).
- **ROW_INSERTED_TIME** (`TIMESTAMP_LTZ`): When the row was written to Snowflake.

ULTRA_EVENTS has no `ROW_UPDATED_TIME` or `ROW_DELETED_TIME`, so there is no deleted-row filter to apply.

## DATA keys: the event

- **DATA:eventId**: A UUID for the event. Not unique across the table, and not a reliable join key (see [Notes](#notes)).
- **DATA:type**: The event type in lowercase with no underscore: `click`, `pageview`, `panelclosed`, `change`. Always matches `EVENT_TYPE`; prefer the column.
- **DATA:date**: The event time as an ISO 8601 UTC string, for example `2026-04-22T18:02:59Z`. Always equal to `EVENT_TIME`; prefer the column.

## DATA keys: who

- **DATA:userId**: The person who acted, as a 32-character hex UUID. Joins to `CDM_LMS.PERSON.STAGE:uuid`. Empty on a very small number of rows.
- **DATA:sessionId**: The Blackboard LMS session the event belongs to, as a numeric string. Present on nearly every row since 2024; absent before 2023 and on part of 2023.

## DATA keys: where

- **DATA:contextType**: `COURSE` when the event happened inside a course; absent otherwise (for example AI Playground events). About four in five rows carry course context.
- **DATA:contextId**: The course, in the Blackboard LMS `_<pk1>_1` form, for example `_12345_1`. Joins to `CDM_LMS.COURSE.SOURCE_ID` on the numeric part only (`_12345_1` matches `SOURCE_ID = '12345'`). Missing on a few hundred rows that have `contextType = 'COURSE'`.

## DATA keys: what

- **DATA:objectId**: What the event was about. Its meaning depends on the event type:
  - On `PAGE_VIEW` rows it is the page path, for example `/courses/_12345_1/outline`.
  - On `CLICK`, `CHANGE` and `PANEL_CLOSED` rows it is an analytics tag naming the control, for example `base.nav.navigation.institution`. The [AVA Reporting Guide](../docs/AVA_Reporting_Guide.md) lists the tags for AVA features; `SQL/ultra_activity_audit_example_course_convert.sql` and `SQL/ultra_activity_audit_example_item_delete.sql` show how to find and use a tag.
- **DATA:interactionUrl**: The full browser URL when the event happened, including any query parameters. Useful for pulling IDs that aren't in other keys, such as the assessment, student and attempt in a grading URL.
- **DATA:interactionContext**: An optional object with extra detail about the event. On about a third of rows. The most common shape is `{"content": {"id": "_123456_1"}}`, the course content item involved, on clicks and page views. Other keys appear on a small number of rows and vary by feature.

## DATA keys: device and network

- **DATA:ipAddress**: The client IP address.
- **DATA:userAgent**: The browser's user agent string.
- **DATA:screenDimension**: An object with the browser's `innerHeight`, `innerWidth`, `outerHeight` and `outerWidth`. On `PAGE_VIEW` rows only.

## DATA keys: instance

- **DATA:productId**: Always `LEARN_ULTRA`.
- **DATA:instanceId**: One value for every row on an instance. On the sample instance it is a hosting region name, not an institution identifier.
- **DATA:clientId**: One value for every row on an instance. Not a per-browser or per-user identifier.

## Notes

| Topic | Detail |
|---|---|
| **Joining to people and courses** | `DATA:userId` = `CDM_LMS.PERSON.STAGE:uuid`; `DATA:contextId` numeric part = `CDM_LMS.COURSE.SOURCE_ID`. Use a `LEFT JOIN` to `PERSON`: Student Preview users and other short-lived accounts appear in ULTRA_EVENTS but may never reach `CDM_LMS.PERSON`, and an inner join drops their events silently. See [Best Practices & Data Notes](../docs/best-practices.md). |
| **Clicks, not content** | Rows record that someone clicked, viewed or changed something. No text a person typed, and no AI output, reaches this table. |
| **Duplicate rows** | On the sample instance, about 7,500 `UUID` values from May 2021 to August 2023 appear on two or more rows with different event times; none since. `DATA:eventId` is also not unique. For counts that reach back before September 2023, count distinct `UUID` and `EVENT_TIME` pairs, which removes almost all of them. |
| **UUID and eventId** | Until 2023 the `UUID` suffix equals `DATA:eventId`; from 2024 on it never does. Treat them as unrelated. |
| **Load time** | Most rows reach Snowflake within an hour of `EVENT_TIME`. On about a third of sampled rows `ROW_INSERTED_TIME` is a little earlier than `EVENT_TIME` (under an hour), so the difference isn't a reliable measure of load delay. Use `EVENT_TIME` for reporting windows. |
| **Value types** | Cast keys with `::string` before comparing. A handful of rows hold an object instead of text in `objectId` or `interactionUrl`; filter with `IS_VARCHAR(DATA:objectId)` if they get in the way. |
| **Personal data** | `ipAddress`, `userAgent` and `interactionUrl` can identify a person or a device. Leave them out of shared reports unless the report needs them. |
| **Volume** | Every click adds a row, so the table grows quickly. Always filter on `EVENT_TIME` first, and on `EVENT_TYPE` or `DATA:objectId` where you can. |
