
# Snapshot-Style SQL Extracts (Illuminate)

## Overview

This directory contains SQL scripts that generate **Snapshot-style data extracts** using data available in **Illuminate (Blackboard Data)**. These extracts are intended to be **structurally similar** to Blackboard **Snapshot SIS flat files**, but they are **not official Snapshot exports**.

Each script produces one Snapshot object type:

| File | Snapshot object | Description |
|---|---|---|
| `snapshot_users.sql` | Users (Person) | External person key, user ID, student ID, name, email, institution and system roles, availability, row status and data source key. |
| `snapshot_courses.sql` | Courses | External course key, course ID, name, description, start and end dates, parent course key, term key, availability, row status and data source key, plus a `_TERM_NAME` helper column. |
| `snapshot_enrollments.sql` | Course Memberships | External course and person keys, role, availability and row status. Illuminate doesn't hold the data source key for membership records. |
| `snapshot_ih_nodes.sql` | Institution Hierarchy | External node key, name, parent node key and description. |
| `snapshot_course_association.sql` | Course Associations | External course and node keys, primary association flag, and placeholder association key and data source key. Illuminate supplies neither; the header shows how to derive the association key. |

---

## Reference

Unofficial Snapshot SIS object specs (field lists, formats, headers) are maintained at:
https://github.com/jkelley-blackboard/Blackboard-SIS-Integration-Resources/blob/main/snapshot/specs/

---

## Important Notes

- These SQL files generate **Snapshot-like outputs**, not Blackboard-generated Snapshot files.
- Field availability is limited to what is stored in Illuminate; some Snapshot fields are:
  - **Derived** (e.g., association keys), or
  - **Supplied via placeholders** where no authoritative source exists.
- Blackboard-generated identifiers (such as internal external association keys) are **not recoverable** from Illuminate once lost.

All scripts include inline comments documenting:
- Derived values
- Placeholder usage
- Known limitations

---

## Assumptions and Conventions

- External keys are sourced from `STAGE['batch_uid']` where available.
- JSON fields are accessed using **bracket notation** (`['key']`) for clarity and safety.
- Output column names are **fully capitalized** and **quoted**.
- Date fields (where applicable) follow Snapshot-compatible formats (`YYYYMMDD`).
- Only fields defined by the relevant Snapshot object header are included.

---

## Load Order (If Used for Provisioning)

If these outputs are used to seed or reload data in Blackboard, the recommended processing order is:

1. Institution Hierarchy  
2. Courses  
3. Course Associations  
4. Users  
5. Course Memberships

---

## Disclaimer

These scripts are provided **"AS IS"**, without warranty or support of any kind.  
They are intended for analysis, validation, or controlled integration scenarios where official Snapshot SIS files are unavailable.
