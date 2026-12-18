# Supported preferences

The host supplies a task label and any relevant topics. A blank topic applies to that whole task family. A report on conversion also matches percentage precision. Current one-off instructions win. Only the fixed choices below can be stored.

| Key | Task | Topic | Supported choices | Check |
|---|---|---|---|---|
| email.paragraphs | email | professional | Use short paragraphs. / Use detailed paragraphs. | Guidance |
| email.signoff | email | professional | End with Kind regards. / End with Best wishes. | Guidance |
| email.spelling | email |  | Use British spelling. / Use American spelling. | Guidance |
| email.spelling.professional | email | professional | Use British spelling. / Use American spelling. | Guidance |
| email.subject | email | professional | Start with a subject line. / Omit the subject line. | Guidance |
| email.tone | email | professional | Use a friendly tone. / Use a formal tone. | Guidance |
| file.date | naming |  | Start filenames with YYYY-MM-DD. / Start filenames with day, abbreviated month and year. | names |
| file.separator | naming |  | Separate words with underscores. / Separate words with hyphens. | names |
| mark.breakdown | marking |  | Show marks per question. / Show only the overall mark. | Guidance |
| mark.check | marking | claimed_total | Check the total and show the addition. / Check the total and give only the corrected result. | marks |
| mark.format | marking |  | Give scores as fractions only. / Give scores as percentages only. | Guidance |
| mark.order | marking |  | Show the total first. / Show the total last. | marks |
| math.example | maths | explanation | Include a worked numerical example. / Give the rule without an example. | Guidance |
| math.form | maths | square_root | Give exact square roots. / Round square roots to two decimal places. | Guidance |
| math.method | maths | algebra | Show the rearrangement before the answer. / Give only the final answer. | Guidance |
| notes.format | meeting |  | Use bullet points. / Use prose paragraphs. | Guidance |
| notes.order | meeting |  | Start with action items. / Put decisions before actions. | Guidance |
| pack.folder | delivery |  | Group proposed files by type. / Propose a flat folder. | Guidance |
| pack.working | delivery |  | Exclude working spreadsheets. / Include working spreadsheets only in proposals, subject to the approved manifest. | pack |
| report.currency | report | hkd | Write Hong Kong amounts with HKD. / Write Hong Kong amounts with HK$. | Guidance |
| report.definition | report | conversion | Divide sign-ups by unique visitors. / Divide sign-ups by total visits. | conversion |
| report.heading | report |  | Use Findings as the first heading. / Use Results as the first heading. | Guidance |
| report.length | report |  | Keep reports concise. / Give detailed reports. | Guidance |
| report.precision | report | percentages | Show percentages to one decimal place. / Show percentages to two decimal places. | conversion |

A check identifies the relevant checker. It does not certify every wording choice. The marks checker verifies totals and optional order. Campaign precision applies to the labelled slide rate. Delivery manifests allow only a PPTX and one or more PDFs. A proposed list can include working files without expanding the ZIP allowlist.

## Recognition boundaries

Use direct English corrections, for example “Use British spelling and short paragraphs in my professional emails.” Supported compound statements commit together. A request such as “Make this report shorter” stays local. An unsupported, ambiguous, quoted or contradictory compound request produces no new default. The host should pass the full relevant statement including any one-off qualifier. The server does not see the raw conversation.

Every accepted change is immediately durable and shared across local clients. Repeated identical values do not advance the revision. Stale replacements fail atomically. A paused rule stays paused until explicitly resumed or restored. A broader spelling rule and a professional-only one use the most recent applicable revision. There is no expiry or project setting.

See the [synthetic trial prompts](../evaluation/desktop-trials.csv) for examples. These are development fixtures. Their presence does not establish that either host will call a tool.
