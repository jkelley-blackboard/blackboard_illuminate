# Blackboard Illuminate — SQL Resources

![Status](https://img.shields.io/badge/status-active-brightgreen)
![Platform](https://img.shields.io/badge/platform-Blackboard%20Illuminate-blue)

Personal collection of SQL queries, field references, and integration guides for working with **Blackboard Illuminate** analytics data in Snowflake.

📖 **[View the documentation site](https://jkelley-blackboard.github.io/blackboard_illuminate)**

> **Disclaimer:** Nothing on this site supersedes the [official Blackboard Illuminate documentation](https://help.blackboard.com/Anthology_Illuminate) or any agreement your institution has with Blackboard. These resources are supplemental only — provided as-is, without warranty or support.

---

## Contents

| Directory | Description |
|---|---|
| `SQL/` | Snowflake SQL queries for analytics and reporting |
| `SQL/AI/` | AVA, AI Conversation and AI Design Assistant reporting |
| `SQL/Data_Monitoring/` | CDM insert freshness monitoring queries |
| `SQL/Snapshot_Equivalents/` | Snapshot-style data extracts |
| `docs/` | Integration guides and connection documentation |
| `mappings/` | Field references for core CDM tables (PERSON, COURSE, PERSON_COURSE, TERM) and `CDM_TLM.ULTRA_EVENTS` |
| `scripts/` | `run_sql.py`, for running and checking queries locally |

To add or change a query, follow the file naming and `params` CTE conventions in the [SQL README](SQL/README.md#conventions).

---

## Author

Jeff Kelley — jeff.kelley@blackboard.com
