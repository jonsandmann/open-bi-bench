# Councils: city council agendas and votes

What the data is: one year of full-council meetings (dated 24 Nov 2025 to 24 Nov 2026) from eight US cities that
publish their meetings through Legistar: Seattle, Bellevue, Oakland, Boston, Madison, Denver, Phoenix and San José.
Every agenda line, what the council did with it, and each member's vote where a roll call was recorded.
Committees are not included, and cancelled meetings are dropped.

The data comes from the Hugging Face dataset [jonsandmann/council-votes](https://huggingface.co/datasets/jonsandmann/council-votes)
(pinned in `data/sources/councils.json`). `views.sql` turns its files into the model's tables;
`councils.osi.yaml` describes them in the Open Semantic Interchange format.

## Things to know before comparing cities

- Cities record votes differently. Denver, Oakland and Phoenix take one roll call for a whole block of items and copy
  it onto every item, so count votes once per member per roll call (distinct `vote_key`) and roll calls as distinct
  `roll_call_key`. Boston records no roll calls, Madison only contested ones, and Bellevue and San José record no
  actions or votes at all.
- Denver's agenda items stop at 1 June 2026 and Phoenix's cover December 2025 to February 2026 (`city.coverage`).
- The dollar figure is the first amount in an item's title. It repeats on every reading of a matter, so add up
  `money_counted` (each city and matter once, decided items only), never `money_usd`. Two figures that are not city
  money are left out of `money_counted`: Oakland's resolution on state Proposition 1 ($11.25 billion) and a Boston
  request for information on $558.7 million of federal ARPA money.
- Topics come from a pattern match on the title and are roughly 70 to 77% right, so read topic splits as rough.

## Tables

- `fact_meeting`: one row per full-council meeting (295).
- `fact_item`: one row per agenda line (16,206), with whether it was decided, its consent flag, its topic, the dollar figure in its title and its roll call.
- `fact_vote`: one row per member per item with a roll call (24,541); a block roll call repeats the same votes on every item it covers (10,024 distinct votes).
- `member`: the 66 council members who appear on a roll call.
- `city`: the eight councils and how each records votes (a fixed table).
- `topic`: the 20 agenda topics (a fixed list).
- `vote_value`: each published vote value and its group: Yes, No, Abstain, Absent, Other (a fixed table).
- `date`: one row per day, 1 Nov 2025 to 31 Dec 2026.

## Metrics

| metric | SQL | what it means |
|---|---|---|
| `meetings` | `COUNT(fact_meeting.meeting_key)` | Full-council meetings held. |
| `agenda_items` | `COUNT(fact_item.item_key)` | Agenda lines, decided or not. Bellevue and San José have agenda lines only. |
| `decided_items` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.decided = 1)` | Agenda lines whose recorded action is a decision. Zero for Bellevue and San José, whose records carry no actions. |
| `items_with_roll_call` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL)` | Items with a recorded roll call. A block roll call counts once per item it covers. |
| `roll_calls` | `COUNT(DISTINCT fact_item.roll_call_key)` | Distinct roll calls: the times members actually voted. A block of 40 consent items is one roll call. |
| `unanimous_items` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.unanimous = 1)` | Items with a roll call that had at least one yes and no no votes. |
| `unanimous_share_per_item` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.unanimous = 1) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL), 0)` | Unanimous items over items with a roll call: the flattering count, since a block roll call repeats on every item in it (Denver 89.9%). |
| `unanimous_roll_calls` | `COUNT(DISTINCT fact_item.roll_call_key) FILTER (WHERE fact_item.unanimous = 1)` | Distinct roll calls with at least one yes and no no votes. |
| `unanimous_share_per_roll_call` | `COUNT(DISTINCT fact_item.roll_call_key) FILTER (WHERE fact_item.unanimous = 1) / NULLIF(COUNT(DISTINCT fact_item.roll_call_key), 0)` | Unanimous roll calls over roll calls: how often the council was unanimous when it actually voted (Denver 60.6%, Oakland 69.6%, Seattle 96.7%). Madison records roll calls only when contested and Boston none, so their figures are artifacts or blank. |
| `share_of_roll_call_items_in_blocks` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.block_size > 1) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL), 0)` | Share of roll-call items decided in a block with other items. |
| `own_vote_roll_calls` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.block_size = 1)` | Items voted on their own (block size 1). Being voted alone is itself selected for controversy. |
| `split_share_of_own_votes` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.block_size = 1 AND fact_item.unanimous = 0) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.block_size = 1), 0)` | Share of items voted on their own that drew a no vote (or had no yes). Measures what gets pulled for its own vote, not what is controversial in general. |
| `consent_items` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.decided = 1 AND fact_item.consent = 1)` | Decided items carrying Legistar's own consent flag (not a guess from the title). Seattle, Madison and Boston barely use the flag. |
| `consent_share_of_decided` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.decided = 1 AND fact_item.consent = 1) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.decided = 1), 0)` | Consent items over decided items (Oakland 82.7%). |
| `unanimous_share_on_consent` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.unanimous = 1 AND fact_item.consent = 1) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.consent = 1), 0)` | Unanimous share per item on consent items. Near 100% by construction: a member who objects pulls the item first. |
| `unanimous_share_off_consent` | `COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.unanimous = 1 AND fact_item.consent = 0) / NULLIF(COUNT(fact_item.item_key) FILTER (WHERE fact_item.roll_call_key IS NOT NULL AND fact_item.consent = 0), 0)` | Unanimous share per item on items not on consent (Oakland 63.5%, Denver 56.0%). |
| `decided_dollars` | `SUM(fact_item.money_counted)` | First dollar figure in the titles of decided items, each city and matter counted once, without Oakland's state Prop 1 resolution and Boston's ARPA information request. A title figure is not an appropriation; contract totals include grants and developer agreements the topic pattern filed under contract. |
| `items_with_dollar_figure` | `COUNT(fact_item.money_counted)` | Decided items (each matter once) that carry a dollar figure counted in decided_dollars. |
| `median_dollar_figure` | `MEDIAN(fact_item.money_counted)` | Median of the title dollar figures counted in decided_dollars (contracts $1.0 million). |
| `member_vote_rows` | `COUNT(fact_vote.vote_key)` | Rows: member x item. Repeats a block roll call once per item; for votes cast use member_votes. |
| `member_votes` | `COUNT(DISTINCT fact_vote.vote_key)` | Distinct member votes: one per member per roll call. |
| `no_votes` | `COUNT(DISTINCT fact_vote.vote_key) FILTER (WHERE vote_value.vote_group = 'No')` | No votes (Opposed, No, Nay), each member's vote on a roll call once (Denver 242, Oakland 40). |
| `absences` | `COUNT(DISTINCT fact_vote.vote_key) FILTER (WHERE vote_value.vote_group = 'Absent')` | Absent, excused or late-arrival entries on roll calls, each once. |
| `members_with_a_no` | `COUNT(DISTINCT fact_vote.member_key) FILTER (WHERE vote_value.vote_group = 'No')` | Members who cast at least one no vote. |

## What OSI can't express here

- **Top dissenter, his or her no votes, and their share of all no votes** (`Top Dissenter`, `Top Dissenter No Votes`,
  `Top Dissenter Share` in the original model): each needs the no votes counted per member first and then the
  largest one picked (with ties broken by name). That is an aggregate of an aggregate, which an OSI metric can't
  hold. Left out; a query answers it with a GROUP BY member and ORDER BY ... LIMIT 1.
- **Attribution** (a fixed text the original model shows on reports) is not a calculation, so it is not a metric. It
  reads: "City council meeting records from each city's Legistar public Web API (Seattle, Bellevue, Oakland, Boston,
  Madison, Denver, Phoenix, San José), 24 Nov 2025 to 24 Nov 2026, full council only."
- **Shares return blank, not zero, when there is nothing to divide by**, as in the original model. The numerators
  are counts, so a share is 0 (not blank) when the denominator is above zero, also as in the original.
- **Once per matter** for the dollar figures is decided in `views.sql` (`money_counted`), not in a metric: which
  reading of a matter came first depends on the order of the source file, which OSI has no way to say.

## Data licence

The agendas, minutes and roll calls are the cities' public meeting records, published by each city's clerk through
Legistar (Granicus); neither the cities nor Granicus attach a licence. Credit each city's clerk. The compilation and
the derived columns (`decided`, `topic`, `money_usd`, the item roll-call summary) are dedicated to the public domain
under CC0 1.0. See the dataset's
[LICENSE.md](https://huggingface.co/datasets/jonsandmann/council-votes/blob/93f3880bf2113aeff67776620fc858a82b3e26ce/LICENSE.md).
