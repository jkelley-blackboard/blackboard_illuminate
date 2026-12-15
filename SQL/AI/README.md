# AI and AVA queries

Snowflake SQL for reporting on Blackboard's AI features: AVA (the AI Virtual Assistant), AI Conversations and the AI Design Assistant. Almost all of it reads `CDM_TLM.ULTRA_EVENTS`, the Ultra interface's click telemetry, so it can count who used a feature, where and how often, but not what the AI produced. The [AVA Reporting Guide](https://jkelley-blackboard.github.io/blackboard_illuminate/AVA_Reporting_Guide) explains what each feature can and can't report, and lists the events behind each query.

Each query has a `params` CTE at the top for the reporting window and other settings.

| File | Description |
|---|---|
| `ai_conversations.sql` | Instructors who have at least one AI Conversation-type assessment question in an Ultra course. |
| `ai_conversation_use_counter.sql` | Per-course count of AI Conversation "send" click events and distinct assessments used, from Ultra Events telemetry. |
| `ai_conversation_use_by_assessment.sql` | Per course and assessment: AI Conversation student messages, students and first and last activity. The assessment-level version of `ai_conversation_use_counter.sql`, with Student Preview activity removed. |
| `ava_grading_feedback_use.sql` | Per course and grader: AVA "Summarize rubric feedback" and "Rewrite feedback" requests, and how often the suggestion was kept, discarded or regenerated. |
| `ava_playground_use.sql` | Per person: AVA AI Playground visits, messages sent, models chosen and institution role. Playground events carry no course context. |
| `ai_design_assistant_use.sql` | Per course, instructor and AI Design Assistant tool (course structure, test questions, assessments, AI Conversations, rubrics, discussions, journals, flashcards, question banks, knowledge checks): times the generator was used, generated content added or discarded, and generate clicks. For course structure and test questions, also the number of AI items the adds created (learning modules, questions), matched by time. Other tools count batches, not individual items, and nothing says what was generated. |

For Ultra Events queries that aren't about AI (a user's clickstream, who converted or deleted course content), see the "Ultra Events" section of the [SQL README](../README.md).

---

Provided as-is, without support or warranty. See the repository [LICENSE](../../LICENSE).
