[← Home](.)

# Merged Courses Guide

> **Disclaimer:** Nothing on this page supersedes the [official Blackboard Illuminate documentation](https://help.blackboard.com/Anthology_Illuminate) or any agreement your institution has with Blackboard. The behavior described here was checked against a demo Illuminate tenant; verify it against your own data before relying on it for reporting.

This guide is for anyone who writes Illuminate SQL against `CDM_LMS` and needs to report merged courses by section. After reading it you can explain how Illuminate stores a merged course, why an enrollment in the parent course doesn't say which section it came from, and how [`CTE_for_merged_enrollments.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/CTE_for_merged_enrollments.sql) works that out.

## Contents

1. [How merged courses work](#how-merged-courses-work): parent and child courses in Blackboard LMS, and where activity happens.
2. [How Illuminate stores a merged course](#how-illuminate-stores-a-merged-course): the one link Illuminate keeps, and the one it doesn't.
3. [A worked example](#a-worked-example): three sections merged into one shell, row by row.
4. [How the CTE finds the child course](#how-the-cte-finds-the-child-course): the join, step by step.
5. [Cases to watch for](#cases-to-watch-for): where the inference gives a surprising answer.
6. [Use the pattern in a report](#use-the-pattern-in-a-report): adapting the CTE.
7. [Reference](#reference): fields and terms.

---

## How merged courses work

A *merged course* is a set of Blackboard LMS courses where several *child courses* (usually SIS sections) are attached to one *parent course*. Institutions merge sections so one instructor can teach several sections in a single course shell. The LMS also calls this cross-listing.

Three facts about the LMS drive everything else in this guide:

- **Enrollments are copied up.** When a student is enrolled in a child course, the LMS also gives them an enrollment in the parent course. The student keeps both enrollment records.
- **Students work in the parent.** The child course is hidden from students. Content, submissions, grades and course activity all belong to the parent course.
- **The LMS remembers the source, Illuminate doesn't.** In the LMS, the copied parent enrollment carries a pointer to the child course it came from. Illuminate doesn't bring that pointer across (next section).

So for a merged course, almost everything you'd report on (activity, grades, submissions) sits on the parent course, while the section a student registered for sits on the child course.

```
            Blackboard LMS                              What the student sees
  ┌──────────────────────────────────┐
  │ BIO101-MERGED  (parent)          │ ◄─────────────── the only course in their list
  │  content, grades, activity       │
  └──────────────────────────────────┘
        ▲            ▲            ▲
        │ merged     │ merged     │ merged
  ┌───────────┐ ┌───────────┐ ┌───────────┐
  │ BIO101-01 │ │ BIO101-02 │ │ BIO101-03 │ ◄──── hidden; hold the SIS section enrollments
  └───────────┘ └───────────┘ └───────────┘
```

## How Illuminate stores a merged course

Illuminate keeps the course-to-course link but not the enrollment-to-course link.

| What | Where it is in Illuminate |
|---|---|
| Which parent a child course belongs to | `CDM_LMS.COURSE.COURSE_PARENT_ID` on the child row, pointing at the parent's `COURSE.ID`. `STAGE:crsmain_parent_pk1` holds the same link as an LMS `pk1`. |
| A student's enrollment in the child course | A `CDM_LMS.PERSON_COURSE` row for the child course. |
| The same student's copied enrollment in the parent course | A second `PERSON_COURSE` row, for the parent course. |
| Which child course a parent enrollment came from | **Not stored.** `PERSON_COURSE` has no child-course column, and its `STAGE` holds only `pk1`. |

Because the last row is missing, you *infer* it: if a person has an enrollment in the parent course and also an enrollment in one of that parent's child courses, that child course is where the parent enrollment came from.

```
 CDM_LMS.COURSE                               CDM_LMS.PERSON_COURSE
 ┌────────────────────────────┐               ┌───────────────────────────────┐
 │ BIO101-01                  │◄──────────────│ Ana Diaz in BIO101-01 (S)     │
 │ COURSE_PARENT_ID ──┐       │               └───────────────────────────────┘
 └────────────────────│───────┘                      │  same PERSON_ID
                      ▼                              ▼  (this match is the inference)
 ┌────────────────────────────┐               ┌───────────────────────────────┐
 │ BIO101-MERGED              │◄──────────────│ Ana Diaz in BIO101-MERGED (S) │
 │ COURSE_PARENT_ID = NULL    │               │ (no pointer back to BIO101-01)│
 └────────────────────────────┘               └───────────────────────────────┘
```

## A worked example

Three sections of Biology 101 are merged into one shell taught by Dr. Lee. The names and course IDs are made up.

**`CDM_LMS.COURSE`**

| ID | COURSE_NUMBER | COURSE_PARENT_ID | STAGE:batch_uid |
|---|---|---|---|
| 900 | BIO101-MERGED | NULL | BIO101-MERGED |
| 901 | BIO101-01 | 900 | 202610.BIO101.01 |
| 902 | BIO101-02 | 900 | 202610.BIO101.02 |
| 903 | BIO101-03 | 900 | 202610.BIO101.03 |

**`CDM_LMS.PERSON_COURSE`**

| ID | Person | COURSE_ID | Role | How the row got there |
|---|---|---|---|---|
| 5001 | Ana Diaz | 901 | S | SIS enrolled her in section 01 |
| 5002 | Ana Diaz | 900 | S | The LMS copied it to the parent |
| 5003 | Ben Okafor | 902 | S | SIS enrolled him in section 02 |
| 5004 | Ben Okafor | 900 | S | The LMS copied it to the parent |
| 5005 | Dr. Lee | 900 | P | Enrolled directly in the parent |

Row 5002 says only "Ana is a student in BIO101-MERGED". To recover her section, the CTE looks for another enrollment of Ana's in a course whose `COURSE_PARENT_ID` is 900, and finds row 5001 in BIO101-01.

**What the CTE returns**

| username | merged_enrollment_ind | reporting_courseId | parent_courseId |
|---|---|---|---|
| adiaz | TRUE | BIO101-01 | BIO101-MERGED |
| bokafor | TRUE | BIO101-02 | BIO101-MERGED |
| dlee | FALSE | BIO101-MERGED | BIO101-MERGED |

Each row is a parent-course enrollment. `reporting_courseId` is the section to report the person under: the child course when one was found, otherwise the course itself. Dr. Lee has no child-course enrollment, so `merged_enrollment_ind` is FALSE and the parent course is used.

## How the CTE finds the child course

The query has two parts: a CTE, `enrollment_map`, that pairs each child enrollment with its parent enrollment, and an outer query that lists parent-level enrollments and attaches the child course where there is one.

**`enrollment_map`** starts from child enrollments and walks up:

| Step | Join or filter | What it does in the example |
|---|---|---|
| 1 | `person_course pc` joined to `course c` on `pc.course_id = c.id` | Takes Ana's row 5001 and its course, BIO101-01. |
| 2 | `c.course_parent_id IS NOT NULL` | Keeps only enrollments in child courses. |
| 3 | `pc.course_role_source_code IN ('S')`, `pc.enabled_ind = TRUE`, `pc.row_deleted_time IS NULL` | Keeps current student enrollments only. |
| 4 | `course parentc` on `parentc.id = c.course_parent_id` | Finds the parent course, BIO101-MERGED (900). |
| 5 | `person_course parentpc` on `parentpc.course_id = parentc.id AND parentpc.person_id = pc.person_id` | Finds the same person's enrollment in the parent: row 5002. This is the inference. |
| 6 | Returns `parentpc.id` with the child's `course_id`, `course_number` and batch UID | Produces the pair 5002 → BIO101-01. |

**The outer query** starts from the other end:

| Step | Join or filter | What it does in the example |
|---|---|---|
| 1 | `course c` with `c.course_parent_id IS NULL` | Keeps courses that aren't children: parents and ordinary unmerged courses. |
| 2 | Joins `person_course` and `person` | Lists every enrollment in those courses: rows 5002, 5004 and 5005. |
| 3 | `LEFT JOIN enrollment_map em ON em.parent_person_course_id = pc.id` | Attaches the child course where a pair exists. The left join keeps Dr. Lee, who has none. |
| 4 | `CASE WHEN em.child_course_number IS NULL ...` | Sets `merged_enrollment_ind` and picks `reporting_courseId`. |

Ordinary, unmerged courses pass through the outer query too, with `merged_enrollment_ind` FALSE. One query therefore covers the whole catalog, with each enrollment reported under the course a student registered for.

## Cases to watch for

The inference matches on person and parent course only, so a few situations give a result you might not expect. On the demo tenant, all child-course enrollments had a matching parent enrollment, and 4 people were enrolled in two child courses of the same parent.

| Situation | What the CTE returns | What to do |
|---|---|---|
| A person is enrolled in two child courses of the same parent (for example, a section change where the old enrollment wasn't removed) | Two rows for one parent enrollment, one per child course | Decide which wins (most recent `ENROLLMENT_TIME`, or active only), or count distinct parent enrollments |
| Someone is enrolled directly in the parent (instructors, TAs, manual adds) | One row, `merged_enrollment_ind` FALSE, parent course as `reporting_courseId` | Expected. Filter on role if your report is students only |
| The person is a student in the child course but has another role in the parent | Still matched, because the parent enrollment's role isn't checked | Add a role filter on `parentpc` |
| The child or parent enrollment, or the course, has been deleted | The outer query doesn't filter deletions, so deleted parent enrollments and courses can appear | Add `row_deleted_time IS NULL` (or `ACTIVE = 1`) on `pc`, `parentpc` and the courses |
| A course is removed from a merge | Its `COURSE_PARENT_ID` goes back to NULL, so its history no longer maps to the parent | Report from the current state, or keep your own dated snapshot of the merge |

The SQL file's header lists the same filters it leaves out on purpose. It's an illustration of the join, not a finished report.

## Use the pattern in a report

Use this pattern whenever you report activity, grades or enrollment counts for merged courses by section. Activity is recorded against the parent course, so you attach the child course to the parent enrollment rather than looking for activity in the child.

1. Copy the `enrollment_map` CTE into your query.
2. To match your population, change the role filter in step 3 of the CTE. For students, `pc.student_ind = TRUE` is a better test than the role code, because it leaves out Student Preview users.
3. Add deletion and active filters to the parent enrollment and the courses (see the previous table).
4. Join your fact table (for example `CDM_LMS.COURSE_ACTIVITY`) to the parent course and parent enrollment as usual.
5. Left join `enrollment_map` on the parent enrollment's `PERSON_COURSE.ID`, and group by `COALESCE(em.child_course_number, c.course_number)`.
6. To check the result, compare row counts with and without the join to `enrollment_map`. A higher count with the join means some people match two child courses (first row of the previous table).

## Reference

### Fields

| Table | Field | Role in merged courses |
|---|---|---|
| `CDM_LMS.COURSE` | `COURSE_PARENT_ID` | On a child course, the parent's `COURSE.ID`. NULL on parents and unmerged courses. |
| `CDM_LMS.COURSE` | `STAGE:crsmain_parent_pk1` | The parent's LMS `pk1`; the source value for `COURSE_PARENT_ID`. |
| `CDM_LMS.COURSE` | `COURSE_NUMBER` | The visible Course ID; what the CTE returns as the child or parent course ID. |
| `CDM_LMS.COURSE` | `STAGE:batch_uid` | The external course key, usually the SIS section key on child courses. |
| `CDM_LMS.PERSON_COURSE` | `ID` | The enrollment key the CTE joins on (`parent_person_course_id`). |
| `CDM_LMS.PERSON_COURSE` | `PERSON_ID`, `COURSE_ID` | The pair that ties a child enrollment to the matching parent enrollment. |
| `CDM_LMS.PERSON_COURSE` | `STAGE` | Holds only `pk1`. No child-course pointer, which is why the child course has to be inferred. |

Field details: [COURSE field reference](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/COURSE_Field_Reference.md), [PERSON_COURSE field reference](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/PERSON_COURSE_Field_Reference.md).

### Terms

| Term | Meaning |
|---|---|
| Merged course | A parent course plus the child courses attached to it. Also called a cross-listed course. |
| Parent course | The course students use. `COURSE_PARENT_ID` is NULL. |
| Child course | A section attached to a parent. Hidden from students; holds the SIS enrollment. |
| Copied enrollment | The parent-course enrollment the LMS creates for each child-course enrollment. |
| Direct enrollment | A parent-course enrollment with no child behind it, such as the instructor's. |
| Reporting course ID | The course an enrollment is reported under: the child course if one was found, otherwise the course itself. |

---

*Author: jeff.kelley@blackboard.com*
