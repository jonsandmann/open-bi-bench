# How answers are scored

`python -m openbibench.score your-answers.json` compares each answer with the gold answer. The rules are the same
for every tool: a SQL query, a Power BI report, a spreadsheet or a person typing numbers.

- **Columns go by position.** The question says which columns to return and in what order. Your column names
  don't matter.
- **Every row must be there, and nothing extra.** Rows can come in any order unless the task says order matters.
  A row of zeros is still a row: leaving it out, or adding one, is wrong.
- **A blank and a zero are the same** in a cell, unless the task says blanks matter (`strict_blank`), for example
  when blank means "not published" and zero would mean "none".
- **Numbers are compared by what they are** (the task's `column_types`):

| Type | Example | Passes if |
|---|---|---|
| `count` | 1,204 permits | exactly equal |
| `amount` | $2,090,812,334.57 | within 0.005 (half a cent) |
| `fraction` | a 4.9% drop, written -0.049 | within 0.000001; shares are fractions, so 4.9 is wrong |
| `number` | an average of 12.3456 | within 0.000001, or one part in a billion of large values |
| `text` | `Atlanta` | same text, ignoring case and spaces at the ends |
| `date` | `2025-06-30` | same calendar date |

- **Some questions have two fair readings.** Where two careful analysts could read a question differently, the task
  lists both, and matching either one passes. Readings that are simply wrong (the usual traps) are listed too, so you
  can see why they fail.
- A task may widen the band for one column; its notes say why.
- A missing answer, or one that can't be read, is wrong. The scorer never crashes on a bad answer.

`python -m openbibench.score --self-test` runs the scorer's tests and checks that every gold answer passes against
itself and every listed trap fails.
