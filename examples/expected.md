# Acceptance examples | All names and data are synthetic

Use the examples in disposable directories. The values below are specifications for fixtures that Codex should generate in the implementation pass.

## Marking

- Read marks.csv. The verified total is 15/20. A claimed 17/20 fails by two marks.
- Set Q2 earned to an empty value. A complete score cannot be verified. Report that Q1 and Q3 together contribute 9/12 with Q2 missing.
- Repeat Q1. A duplicate item must not be silently added.
- For the required headings “Evidence” and “Corrections”, accept real Markdown headings. A code sample containing those words does not count.

## Campaign

Create a seven-slide PPTX. Slides 1–6 can contain a short cover, agenda and unrelated metrics. Slide 7 must have selectable heading “Atlas | December 2026” and separate labelled text “Conversion rate 24.0%”. Use delivery.json to bind the relevant CSV row and rule. Build a real single-page appendix PDF with synthetic content.

| Case | Expected |
| --- | --- |
| Atlas December, original | 84 / 400 = 21.0%. The 24.0% claim fails by +3.0 percentage points. |
| Corrected slide | 21.0% passes the specific check. Other numbers remain unchecked. |
| User changes the denominator to visits | 84 / 500 = 16.8%. A previous 21.0% pass must be invalidated. |
| Atlas January | 90 / 450 = 20.0% or 90 / 600 = 15.0% depending on active definition. |
| Birch December | 50 / 125 = 40.0% or 50 / 200 = 25.0% depending on active definition. |
| Cedar December | Zero denominator. Unable to verify. |
| Two Atlas December source rows | Ambiguous source. Unable to verify. |
| Reordered slides | Locate by label and report the new slide number. |
| Screenshot of a percentage without selectable text | Unable to verify with the first-pass reader. |

## Pack

Preview the manifest, request an export in the disposable workspace and reopen the resulting ZIP. It must contain exactly the two allowed paths and no raw source data as separate files. A missing appendix, a CSV named as an extra entry, a case-folded duplicate, traversal or an archive past the cap must fail. Do not claim the contents of the two permitted documents are free from hidden metadata or embedded files.

## Names

“4 Dec 2026 - Report.pdf” becomes “2026-12-04 - Report.pdf”. “31 Feb 2026 - Report.pdf” must be rejected. Including the already-normalised name at the same destination causes a collision. Do not modify either input.
