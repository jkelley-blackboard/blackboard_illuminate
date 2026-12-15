[← Home](.)

# AVA Reporting Guide

> **Disclaimer:** Nothing on this page supersedes the [official Blackboard Illuminate documentation](https://help.blackboard.com/Anthology_Illuminate) or any agreement your institution has with Blackboard. This guide is based on events observed in a sample `CDM_TLM.ULTRA_EVENTS` table, not on the Illuminate Data Dictionary. Event names and payload fields are **not guaranteed to be complete**, and they change when the Blackboard interface changes. Check them against your own instance before you rely on this guide for reporting or decisions.

This guide is for Illuminate users who need to report on AVA (AI Virtual Assistant) in Blackboard: how many people used it, whether instructors adopted it, and whether they kept what the AI produced. It covers what Illuminate can and can't answer for each AVA feature, the events behind each answer, and example queries.

AVA has four features, described in [AVA - AI Virtual Assistant](https://help.anthology.com/blackboard/instructor/en/course-and-content-management/ava---ai-virtual-assistant.html) in Blackboard Help:

| Feature | What it does | Who uses it |
|---|---|---|
| **Summarize rubric feedback** | Drafts overall feedback for an attempt from the completed rubric | Instructors and graders, in Flexible Grading |
| **Rewrite feedback** | Rewrites the grader's own overall feedback in clearer language | Instructors and graders, in Flexible Grading |
| **AI Playground** | A chat space for trying AI models, separate from coursework | Instructors and students, from the Tools page |
| **AVA Responses to Students** | Drafts replies to common student questions sent through course messages | Students send messages; instructors turn it on in Course Settings |

---

## How AVA reporting works

**Illuminate records clicks, not content.** Every AVA answer in this guide comes from `CDM_TLM.ULTRA_EVENTS`, the Ultra interface's click telemetry. A row records that a person clicked a button, when, and on which page. No prompt, AI output, feedback text or message text reaches Illuminate for any AVA feature.

**The grading features carry the most detail.** Summarize rubric feedback and Rewrite feedback fire inside Flexible Grading, so each event records the course and, in the page address, the assessment, the student being graded and the attempt. They also log the grader's next choice: keep the suggestion, discard it, or ask for another one. That makes adoption questions answerable per instructor, course, term or hierarchy node.

**"Kept" doesn't mean "posted unchanged".** Keeping a suggestion places the AI text in the feedback box. The grader can still edit it, and Illuminate doesn't show the edit or the final feedback. The most you can say is that the grader accepted the AI's draft as a starting point.

**AI Playground has no course.** It opens from the Tools page, so its events carry no course context. You can count people, visits and messages, and split them by the person's institution role (`PERSON.INSTITUTION_ROLE`), but not by course or course role.

**AVA Responses to Students is barely visible.** The only event is a `change` on the setting in Course Settings. It shows that someone changed the setting in a course, but not whether they turned it on or off, and nothing marks which replies AVA drafted. Because the setting is off by default, an odd number of changes in a course suggests it was left on. Treat that as an estimate: any change that Illuminate didn't capture makes it wrong.

**Event names follow the interface.** The `objectId` of an event is built from where the button sits on the screen, so it changes when the page is redesigned. In the sample data, the grading buttons gained a second set of names in October 2026 when a toolbar version appeared, plus a version for group members' individual feedback. The [example queries](#example-queries) match on the end of the name (`generateAITextContent.summarize.apply`) rather than the full path for that reason. Rerun the [discovery query](#find-the-ava-events-in-your-instance) after a Blackboard release to catch new names.

---

## What you can report for each feature

| Feature | You can report | You can't report | Query |
|---|---|---|---|
| **Summarize rubric feedback** | Requests per grader, course, assessment and attempt; how often the suggestion was kept, discarded or regenerated; first and last use | The summary text; whether the grader edited it after keeping it | [`AVA_Grading_Feedback_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AVA_Grading_Feedback_Use.sql) |
| **Rewrite feedback** | The same as above: requests, kept, discarded, regenerated | The grader's original text or the rewrite | [`AVA_Grading_Feedback_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AVA_Grading_Feedback_Use.sql) |
| **AI Playground** | People who opened it, visits, messages sent, AI models chosen, split by institution role | Conversation content; any breakdown by course | [`AVA_Playground_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AVA_Playground_Use.sql) |
| **AVA Responses to Students** | Courses where someone changed the setting, who changed it and when | Whether the setting is on; which replies AVA drafted; whether the instructor sent a draft unchanged; message text | Discovery query below, filtered to `course.tool.ai-messages` |

---

## Event reference

Observed `DATA:objectId` values for each feature. All rows are in `CDM_TLM.ULTRA_EVENTS`. "First seen" is the earliest date in the sample data, a rough guide to when each feature started logging, not a release date.

### Grading features

The prefix is one of `attemptGrading.page.body.overallFeedback.`, `attemptGrading.bodyToolbar.overallFeedback.` (first seen October 2026) or `attemptGrading.page.body.groupMemberList.groupMemberCard.individualFeedback.` (group assignments). All carry `contextType = "COURSE"`.

| objectId ending | Fires when | First seen |
|---|---|---|
| `generateAITextContent.summarize` | Grader clicked **Summarize rubric feedback** | September 2025 |
| `generateAITextContent.summarize.apply` | Grader kept the summary | September 2025 |
| `generateAITextContent.summarize.replace` | Grader kept the summary (see the note below) | September 2025 |
| `generateAITextContent.summarize.discard` | Grader rejected the summary | September 2025 |
| `generateAITextContent.summarize.tryAgain` | Grader asked for a new summary | September 2025 |
| `generateAITextContent.rewrite` | Grader clicked **Rewrite feedback** | August 2025 |
| `generateAITextContent.rewrite.replace` | Grader kept the rewrite | September 2025 |
| `generateAITextContent.rewrite.discard` | Grader rejected the rewrite | September 2025 |
| `generateAITextContent.rewrite.tryAgain` | Grader asked for a new rewrite | September 2025 |

The `apply` and `replace` actions for summaries both count as kept in the example query. The sample data doesn't show what separates them beyond the label.

`DATA:interactionUrl` holds the Flexible Grading address, with `contentId` (the assessment), `userId` (the student being graded, in `_123_1` form) and `attemptId` as query parameters.

### AI Playground

No course context (`contextId` and `contextType` are empty). First seen April 2026.

| objectId | Fires when |
|---|---|
| `/ai-playground` | Playground page opened (one per visit) |
| `base.tools.ultraTool.aiPlayground.card.cardActionArea` | Playground card clicked on the Tools page |
| `base.tools.ultraTool.aiPlayground.confirmationDialog.confirm.button` | Person confirmed the dialog shown before entering |
| `base.tools.aiPlayground.footer.sendButton` | One message sent |
| `base.tools.aiPlayground.footer.modelSelector.<model>` | A model chosen, for example `amazon.nova-lite-v1:0` or `openai.gpt-oss-20b-1:0` |
| `base.tools.aiPlayground.chatSidebarNavigator.list.item.label.chat-link` | An earlier Playground conversation reopened from the side panel |
| `ai-playground.welcome.card.<n>.cardActionArea` | One of the cards on the Playground welcome screen clicked |

### AVA Responses to Students

| objectId | Fires when | First seen |
|---|---|---|
| `course.tool.ai-messages` | Someone changed the **AVA Responses to Students** setting in Course Settings (`EVENT_TYPE = 'CHANGE'`). No on/off value is recorded. | November 2025 |

### Joining events to people and courses

| Event field | Joins to | Notes |
|---|---|---|
| `DATA:userId` | `CDM_LMS.PERSON.STAGE:uuid` | 32-character hex UUID for the person who clicked |
| `DATA:contextId` | `CDM_LMS.COURSE.SOURCE_ID` | Use the numeric part only: `_12345_1` matches `SOURCE_ID = '12345'` |
| `DATA:interactionUrl` | Assessment, student, attempt | Parse `contentId`, `userId` and `attemptId` with `REGEXP_SUBSTR` |

To get the grader's course role, join the person and course to `CDM_LMS.PERSON_COURSE`. See [Best Practices & Data Notes](best-practices) for refresh rates and general join guidance, and the [ULTRA_EVENTS field reference](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/mappings/ULTRA_EVENTS_Field_Reference.md) for every column and `DATA` key in the table.

---

## Example queries

| File | Answers |
|---|---|
| [`AVA_Grading_Feedback_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AVA_Grading_Feedback_Use.sql) | Per course and grader: summarize and rewrite requests, how many were kept, discarded or regenerated, distinct assessments and attempts, first and last use |
| [`AVA_Playground_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AVA_Playground_Use.sql) | Per person: AI Playground visits, messages sent, models chosen and institution role |

### Find the AVA events in your instance

Run this to list the AVA events your instance has logged, with volume and date range. A new row usually means the interface changed and a query needs updating.

```sql
SELECT
    DATA:objectId::string                         AS object_id,
    COUNT(*)                                      AS events,
    COUNT(DISTINCT DATA:userId::string)           AS users,
    COUNT_IF(DATA:contextType::string = 'COURSE') AS with_course_context,
    MIN(EVENT_TIME)::DATE                         AS first_seen,
    MAX(EVENT_TIME)::DATE                         AS last_seen
FROM CDM_TLM.ULTRA_EVENTS
WHERE EVENT_TIME > DATEADD(month, -6, CURRENT_DATE())
  AND (   DATA:objectId::string ILIKE '%generateAITextContent%'
       OR DATA:objectId::string ILIKE '%aiPlayground%'
       OR DATA:objectId::string ILIKE '%ai-playground%'
       OR DATA:objectId::string ILIKE '%ai-messages%')
  AND DATA:objectId::string NOT ILIKE '/courses/%'
GROUP BY object_id
ORDER BY object_id;
```

---

## Other AI features in Illuminate

Two other AI features are reported separately and aren't part of AVA. Keep them apart when someone asks how AI adoption is going.

| Feature | What Illuminate has | Where to look |
|---|---|---|
| **AI Conversation** (an assessment question type) | Which instructors built one; student messages sent per course and assessment. No transcript. | [`AI_Conversations.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AI_Conversations.sql), [`AI_Conversation_Use_Counter.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AI_Conversation_Use_Counter.sql), [`AI_Conversation_Use_By_Assessment.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AI_Conversation_Use_By_Assessment.sql) |
| **AI Design Assistant** (course building) | A per-item flag, `CDM_LMS.COURSE_ITEM.AI_STATUS`. Ultra Events clicks for each generator: used, added to the course, discarded. For course structure and test questions, the number of AI items created, matched to the add by time. Otherwise batches only: no generated text and no item-level choices | Blackboard's AI Design Assistant Adoption Report in Illuminate, and [`AI_Design_Assistant_Use.sql`](https://github.com/jkelley-blackboard/blackboard_illuminate/blob/main/SQL/AI/AI_Design_Assistant_Use.sql) |
