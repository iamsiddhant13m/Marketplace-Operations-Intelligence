# How AI was used in this project

Claude was used as a pair-analyst: it drafted SQL, Python and documents, and the author ran, checked and decided. The aim was speed without giving up accuracy.

## Rules set in the first prompt

1. No invented data, findings or statistics. If it is not in the data, say "Not computable".
2. Never claim a result exists until it has been run locally and the output seen.
3. Label every number: Observed, Derived, Exposure, Scenario, or Not computable.
4. Raw data is never changed. Definitions go in a decision log.
5. Order value is not profit. Freight charged is not logistics cost. Delayed or cancelled order value is exposure, not lost revenue.
6. Explain in simple language, one step at a time.

## Working pattern

- **Phased with approval gates.** Each phase (database, SQL, EDA, tests, segmentation, insights, dashboard) was delivered, run locally, and approved before the next began.
- **Run, then paste back.** Outputs (screenshots, CSVs, row counts) were fed back to Claude, so every claim traces to a real result.
- **Verification built in.** 17 SQL reconciliation checks, 22 SQL-versus-pandas checks, unit tests for the statistics helpers, and a dashboard that checks its own totals on load.
- **Errors fixed in the open.** Examples: a join that inflated sales by 4.5% (found and demonstrated), a test that silently reported "fail to reject" on a missing p-value (changed to "Not computable"), a nested-folder mistake, wrong working folders in the shell.
- **Honest limits.** Claude declined to fake-convert the Brazilian data to Indian data, and the project says plainly that profit is not computable.

## Prompt patterns that worked

| Pattern | Example |
|---|---|
| State the rules once, up front | "Label every number Observed / Derived / Exposure / Scenario. Never invent a result." |
| One step at a time | "Give me one step at a time in easy language, one command per code block." |
| Gate each phase | "Wait for my 'go' before the next phase." |
| Ask for the check, not just the code | "Give the expected value so I can test your DAX against the data." |
| Feed results back | Paste the real output; ask Claude to reconcile it against earlier numbers. |
| Separate evidence from advice | Findings come from data; actions, owners and timings are marked as proposals. |

## What the author did

Chose the dataset and question, ran every script and query, supplied the outputs, approved each phase, and decided what the dashboard should say and not say.
