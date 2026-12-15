# Blackboard Illuminate Data Resources

[View Repository](https://github.com/jkelley-blackboard/blackboard_illuminate)

### Navigation

- [Snowflake Connection Info](Illuminate_Snowflake_Connection_Info)
- [Power BI Integration](Illuminate_PowerBI_Integration_Guide)
- [Best Practices & Data Notes](best-practices)
- [Activity Tracking Guide](Activity_Tracking_Guide)
- [Ally Events Guide](Ally_Events_Guide)
- [AVA Reporting Guide](AVA_Reporting_Guide)
- [Merged Courses Guide](Merged_Courses_Guide)

This site collects SQL queries, field references, and integration guides for working with **Blackboard Illuminate** analytics data in Snowflake.

> **Disclaimer:** Nothing on this site supersedes the [official Blackboard Illuminate documentation](https://help.blackboard.com/Anthology_Illuminate) or any agreement your institution has with Blackboard. These resources are supplemental only — provided as-is, without warranty or support.

## Field References

Column-level documentation for core CDM tables, with links to the Illuminate Data Dictionary:

- [PERSON](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/PERSON_Field_Reference.md) — User/person records
- [COURSE](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/COURSE_Field_Reference.md) — Course and organization records
- [PERSON_COURSE](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/PERSON_COURSE_Field_Reference.md) — Enrollment records
- [TERM](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/TERM_Field_Reference.md) — Term/semester records
- [ULTRA_EVENTS](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/ULTRA_EVENTS_Field_Reference.md) (`CDM_TLM`): Ultra interface clicks, page views and the keys inside `DATA`

---

## SQL Queries

- [Analytics & Reporting](https://github.com/jkelley-blackboard/blackboard_illuminate/tree/main/SQL) — Activity, grades, AI features, enrollment, and more
- [Data Monitoring](https://github.com/jkelley-blackboard/blackboard_illuminate/tree/main/SQL/Data_Monitoring) — CDM insert freshness monitoring and pipeline health
- [Snapshot Equivalents](https://github.com/jkelley-blackboard/blackboard_illuminate/tree/main/SQL/Snapshot_Equivalents) — Snapshot-style data extracts when official Snapshot files are unavailable

---

## Community Resources

- [Illuminate Developers User Group](https://community.anthology.com/home/clubs/illuminate-developers-user-group/overview) — Community forum and monthly office hours
- [Illuminate Help Center](https://help.blackboard.com/Anthology_Illuminate) — Official documentation
- [BBDN SQL Repository](https://github.com/blackboard/BBDN-BlackboardData-Queries) — Community SQL examples
- [Blackboard Data ChatGPT Workspace](https://chatgpt.com/g/g-67b0b8c0b1d4819186026bdcdcc78aa1-blackboard-data-illuminate-ai-developer) — AI-assisted data exploration
- [Blackboard Techies Slack](https://blackboardtechies.slack.com/) — Community Slack (#blackboard-illuminate channel)

---

*Author: jeff.kelley@blackboard.com*
