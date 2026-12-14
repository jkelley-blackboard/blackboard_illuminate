[← Home](.)

# Merged Courses Guide

> **Disclaimer:** Nothing on this page supersedes the [official Blackboard Illuminate documentation](https://help.blackboard.com/Anthology_Illuminate) or any agreement your institution has with Blackboard. We checked what this page says against a demo Illuminate site. Check it against your own data before you rely on it.

This guide is for people who write SQL against Illuminate data and need to report on merged courses. It explains:

- how Illuminate stores a merged course,
- why a student's enrollment in the merged course doesn't tell you which section they signed up for,
- how the query in [`CTE_for_merged_enrollments.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/CTE_for_merged_enrollments.sql) finds that section for you.

## Contents

1. [How merged courses work](#how-merged-courses-work): parent and child courses, and where student work is recorded.
2. [How Illuminate stores a merged course](#how-illuminate-stores-a-merged-course): what Illuminate keeps, and what it leaves out.
3. [A worked example](#a-worked-example): three sections merged into one course, row by row.
4. [How the query finds the section](#how-the-query-finds-the-section): what each part of the query does.
5. [Cases to watch for](#cases-to-watch-for): when the answer may surprise you.
6. [Use the query in a report](#use-the-query-in-a-report): steps to adapt it.
7. [Reference](#reference): fields and terms.

---

## How merged courses work

Schools often teach several sections of the same class together. For example, three sections of Biology 101 might share one instructor and one set of content. In Blackboard LMS, the school does this by *merging* the sections:

- Each section is a *child course*. Child courses usually come from the school's student information system (SIS), the system where students register for classes.
- The child courses are attached to one *parent course*. The parent is the course everyone works in.

The LMS also calls this cross-listing.

Three things about merged courses matter for reporting:

- **Every student has two enrollments.** When a student is enrolled in a child course, the LMS also enrolls them in the parent course. Both enrollments exist.
- **Students only use the parent course.** Students never see the child course. Their content, submissions, grades and activity are all recorded in the parent course.
- **Illuminate doesn't keep the link between the two enrollments.** The LMS knows which child course each parent enrollment came from. Illuminate doesn't copy that information (see the next section).

So the student's work is recorded in the parent course, but the section they signed up for is the child course. To report work by section, you have to connect the two.

```
            Blackboard LMS                              What the student sees
  ┌──────────────────────────────────┐
  │ BIO101-MERGED  (parent)          │ ◄─────────────── the only course in their list
  │  content, grades, activity       │
  └──────────────────────────────────┘
        ▲            ▲            ▲
        │ merged     │ merged     │ merged
  ┌───────────┐ ┌───────────┐ ┌───────────┐
  │ BIO101-01 │ │ BIO101-02 │ │ BIO101-03 │ ◄──── hidden from students; hold the section enrollments
  └───────────┘ └───────────┘ └───────────┘
```

## How Illuminate stores a merged course

Illuminate knows which parent each child course belongs to. It doesn't know which child course each parent enrollment came from.

| What you want to know | Where to find it in Illuminate |
|---|---|
| Which parent a child course belongs to | `COURSE_PARENT_ID` on the child course's row in `CDM_LMS.COURSE`. It holds the parent course's `ID`. |
| A student's enrollment in a section | A row in `CDM_LMS.PERSON_COURSE` for the child course. |
| The same student's enrollment in the parent course | A second row in `PERSON_COURSE`, for the parent course. |
| Which section a parent enrollment came from | **Not stored anywhere.** |

You can still work it out. If a person is enrolled in the parent course and also in one of its child courses, that child course is their section.

```
 CDM_LMS.COURSE                               CDM_LMS.PERSON_COURSE
 ┌────────────────────────────┐               ┌───────────────────────────────┐
 │ BIO101-01                  │◄──────────────│ Ana Diaz in BIO101-01 (S)     │
 │ COURSE_PARENT_ID ──┐       │               └───────────────────────────────┘
 └────────────────────│───────┘                      │  same person
                      ▼                              ▼  (the query matches these)
 ┌────────────────────────────┐               ┌───────────────────────────────┐
 │ BIO101-MERGED              │◄──────────────│ Ana Diaz in BIO101-MERGED (S) │
 │ COURSE_PARENT_ID = NULL    │               │ (doesn't say "from BIO101-01")│
 └────────────────────────────┘               └───────────────────────────────┘
```

## A worked example

Three sections of Biology 101 are merged into one course taught by Dr. Lee. The names and course IDs are made up.

**Courses (`CDM_LMS.COURSE`)**

| ID | COURSE_NUMBER | COURSE_PARENT_ID | STAGE:batch_uid |
|---|---|---|---|
| 900 | BIO101-MERGED | NULL | BIO101-MERGED |
| 901 | BIO101-01 | 900 | 202610.BIO101.01 |
| 902 | BIO101-02 | 900 | 202610.BIO101.02 |
| 903 | BIO101-03 | 900 | 202610.BIO101.03 |

The three sections all have 900 in `COURSE_PARENT_ID`, so they all belong to BIO101-MERGED.

**Enrollments (`CDM_LMS.PERSON_COURSE`)**

| ID | Person | COURSE_ID | Role | Where the row came from |
|---|---|---|---|---|
| 5001 | Ana Diaz | 901 | S (student) | The SIS enrolled Ana in section 01 |
| 5002 | Ana Diaz | 900 | S (student) | The LMS added Ana to the parent |
| 5003 | Ben Okafor | 902 | S (student) | The SIS enrolled Ben in section 02 |
| 5004 | Ben Okafor | 900 | S (student) | The LMS added Ben to the parent |
| 5005 | Dr. Lee | 900 | P (instructor) | Enrolled straight into the parent |

Row 5002 only says "Ana is a student in BIO101-MERGED". To find Ana's section, the query looks for another enrollment for Ana in one of BIO101-MERGED's child courses. It finds row 5001, in BIO101-01.

**What the query returns**

| username | merged_enrollment_ind | reporting_courseId | parent_courseId |
|---|---|---|---|
| adiaz | TRUE | BIO101-01 | BIO101-MERGED |
| bokafor | TRUE | BIO101-02 | BIO101-MERGED |
| dlee | FALSE | BIO101-MERGED | BIO101-MERGED |

There's one row per enrollment in the parent course:

- `merged_enrollment_ind` is TRUE when the query found a section for the person.
- `reporting_courseId` is the course to report the person under. It's their section when one was found. Otherwise it's the parent course.

Dr. Lee isn't enrolled in any section, so that row shows FALSE and the parent course.

## How the query finds the section

The query is built in two parts. The first part is a *CTE* (common table expression): a small query you give a name to at the top, after the word `WITH`. The rest of the query can then use it as if it were a table. A CTE isn't saved anywhere. It exists only while the query runs. Here, the CTE is called `enrollment_map`.

```sql
WITH enrollment_map AS (     -- part 1: the CTE, which matches section to parent enrollment
    SELECT ...
)
SELECT ...                   -- part 2: the main query, which lists parent enrollments
FROM cdm_lms.course c
...
LEFT JOIN enrollment_map em ON em.parent_person_course_id = pc.id
```

**Part 1, the CTE (`enrollment_map`),** starts with section enrollments and finds the matching parent enrollment for each:

| Step | What the SQL does | In the example |
|---|---|---|
| 1 | Takes each enrollment and its course | Ana's row 5001, in BIO101-01 |
| 2 | Keeps only enrollments in child courses (`course_parent_id IS NOT NULL`) | BIO101-01 is a child course, so row 5001 stays |
| 3 | Keeps only current student enrollments: role `S`, `ACTIVE = 1` (the enrollment is both enabled and available) and not deleted | Row 5001 is a current student enrollment |
| 4 | Looks up the parent course (`parentc.id = c.course_parent_id`) | Finds BIO101-MERGED (900) |
| 5 | Finds the same person's enrollment in that parent course, if it's also active and not deleted | Finds row 5002. This is the match. |
| 6 | Returns the parent enrollment's ID, with the section's course ID and SIS key | 5002 goes with BIO101-01 |

**Part 2, the main query,** starts with parent enrollments and adds the section to each:

| Step | What the SQL does | In the example |
|---|---|---|
| 1 | Takes every course that isn't a child (`course_parent_id IS NULL`) | BIO101-MERGED, plus any course that isn't merged |
| 2 | Lists everyone enrolled in those courses | Rows 5002, 5004 and 5005 |
| 3 | Adds the section from the CTE where there is one (`LEFT JOIN enrollment_map`) | Ana and Ben get their sections. A `LEFT JOIN` keeps rows with no match, so Dr. Lee stays in. |
| 4 | Fills in the result columns (`CASE WHEN ...`) | Sets `merged_enrollment_ind` and `reporting_courseId` |

Courses that aren't merged also go through the main query. Their enrollments come out with `merged_enrollment_ind` FALSE. So one query covers every course, and each enrollment is reported under the course the student signed up for.

## Cases to watch for

The query matches on two things only: the person and the parent course. In a few cases the answer may not be what you expect.

On the demo site, every section enrollment had a matching parent enrollment. Four people were enrolled in more than one section of the same parent course, and all of them were instructors or teaching assistants who teach several sections. The query only looks at students, so they don't cause duplicate rows. If you change the query to include instructors, each of them gets one row per section (first row of the table below).

| What happened | What the query gives you | What to do |
|---|---|---|
| A person is in two active sections of the same parent. For example, an instructor who teaches both, or a student whose old section was never ended. | Two rows for the same parent enrollment, one for each section | Pick one (for example, the newest by `ENROLLMENT_TIME`), or count each parent enrollment once |
| A student changed sections, and the old section enrollment was deleted, disabled or made unavailable | One row, for the new section only, because the query skips section enrollments that aren't active | Nothing. This is the result you want. |
| The parent enrollment is disabled, but the section enrollment is still active. The demo site had 27 of these. | One row, with FALSE and the parent course, because the query skips parent enrollments that aren't active. The person still appears, because the main query lists every parent enrollment. | If your report should only include people who can get into the course, add `ACTIVE = 1` to the main query |
| Someone was enrolled straight into the parent: instructors, teaching assistants, people added by hand | One row, with FALSE and the parent course | This is expected. If your report is students only, filter by role. |
| The person is a student in the section but has a different role in the parent | Still a match, because the query doesn't check the role in the parent | Add a role filter for the parent enrollment (`parentpc`) |
| An enrollment or a course was deleted | The CTE skips deleted enrollments, but the main query doesn't. Deleted parent enrollments and courses can still show up. | Add `row_deleted_time IS NULL`, and `ACTIVE = 1` if you want, to the enrollments and courses in the main query |
| A section was taken out of the merge | Its `COURSE_PARENT_ID` goes back to NULL, so it no longer links to the parent | Report on the current setup, or keep your own dated copy of which sections were merged |

The SQL file leaves the main query's filters out on purpose, and its header lists them. It shows how the match works. It isn't a finished report.

## Use the query in a report

Use these steps when you report activity, grades or enrollment counts for merged courses by section. The student's work is recorded in the parent course, so you add the section to the parent enrollment. Don't look for activity in the section itself: there won't be any.

1. Copy the `enrollment_map` CTE to the top of your query.
2. Change the role filter in the CTE to match the people you want. For students, use `pc.student_ind = TRUE` instead of the role code, because it leaves out Student Preview users.
3. Add filters for deleted and inactive records to the main query: the parent enrollment and the courses (see the previous table). The CTE already has them.
4. Join your data (for example `CDM_LMS.COURSE_ACTIVITY`) to the parent course and the parent enrollment, the same way you normally would.
5. Add `enrollment_map` with a `LEFT JOIN` on the parent enrollment's `PERSON_COURSE.ID`. Group your results by `COALESCE(em.child_course_number, c.course_number)`. This uses the section when there is one, and the course otherwise.
6. To check your results, count the rows with and without the `enrollment_map` join. If there are more rows with the join, some people are in two sections of the same parent (first row of the previous table).

## Reference

### Fields

| Table | Field | What it's for |
|---|---|---|
| `CDM_LMS.COURSE` | `COURSE_PARENT_ID` | On a child course, the `ID` of its parent course. Empty (NULL) on parent courses and courses that aren't merged. |
| `CDM_LMS.COURSE` | `STAGE:crsmain_parent_pk1` | The same link, using the LMS's own ID for the parent course. |
| `CDM_LMS.COURSE` | `COURSE_NUMBER` | The Course ID people see in the LMS. The query returns it for both the section and the parent. |
| `CDM_LMS.COURSE` | `STAGE:batch_uid` | The course's external key. On a section, this is usually its SIS key. |
| `CDM_LMS.PERSON_COURSE` | `ID` | The enrollment's ID. The query joins on it (`parent_person_course_id`). |
| `CDM_LMS.PERSON_COURSE` | `PERSON_ID`, `COURSE_ID` | Who is enrolled, and in which course. The query uses them to match a section enrollment to a parent enrollment. |
| `CDM_LMS.PERSON_COURSE` | `ACTIVE` | `1` when the enrollment is both enabled and available. The CTE requires it on both the section and the parent enrollment. |
| `CDM_LMS.PERSON_COURSE` | `STAGE` | Holds only the LMS's own ID for the enrollment. Nothing in it says which section a parent enrollment came from. |

More detail: [COURSE field reference](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/COURSE_Field_Reference.md), [PERSON_COURSE field reference](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/PERSON_COURSE_Field_Reference.md).

### Terms

| Term | Meaning |
|---|---|
| CTE (common table expression) | A named query at the top of a SQL statement, after `WITH`. The rest of the statement can use it like a table. It isn't saved. |
| Merged course | A parent course and the child courses attached to it. Also called a cross-listed course. |
| Parent course | The course students actually use. Its `COURSE_PARENT_ID` is empty. |
| Child course | A section attached to a parent course. Students don't see it. It holds the enrollment from the SIS. |
| SIS | Student information system: the school's system for registering students in classes. |
| Section | In this guide, the same as a child course: the class a student signed up for. |
| Reporting course ID | The course an enrollment is reported under: the student's section if one was found, otherwise the course itself. |

---

*Author: jeff.kelley@blackboard.com*
