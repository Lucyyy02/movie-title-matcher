# Movie Title Matcher

A dbt + DuckDB pipeline that matches MovieLens movie titles to IMDb IDs, scored against MovieLens' own IMDb links as ground truth.

Matching titles across catalogs is harder than it looks. The two sources write the same film differently:

| MovieLens | IMDb |
| --- | --- |
| `Matrix, The (1999)` | `The Matrix` |
| `City of Lost Children, The (Cité des enfants perdus, La) (1995)` | `The City of Lost Children` / `La cité des enfants perdus` |
| `Auberge espagnole, L' (2002)` | `L'auberge espagnole` |
| `Jungle Book, The (1967)` | three films called `The Jungle Book` (1967, 1994, 2016) |

## Architecture

```
 SOURCES          STAGING                 INTERMEDIATE                   MARTS               EVALUATION
 MovieLens  ──▶  stg_movielens__movies ─┐
                 stg_movielens__links   │
                                        ├─▶ int_movielens__titles_parsed ─┐
 IMDb       ──▶  stg_imdb__titles ──────┤                                 ├─▶ int_title_match_candidates ─▶ fct_title_matches ─▶ eval_match_quality
                 stg_imdb__akas         └─▶ int_imdb__titles_keyed ───────┘
```

- **Staging:** renames and type casts only. MovieLens IMDb IDs are rebuilt into the `tt0114709` form.
- **Intermediate:** parses MovieLens titles (year, alternate title, trailing articles in 8 languages), normalizes both sides to a shared key, and generates candidate pairs by tier.
- **Marts:** keeps one best match per title, then enforces one title per IMDb ID so no film is mapped twice.
- **Evaluation:** precision, recall, and coverage per tier against ground truth.

### Matching tiers

| Tier | Rule | Status |
| --- | --- | --- |
| exact | Display title identical, same year | Done |
| normalized | Normalized title identical, year within ±1 | Done |
| alternate title | Any MovieLens title (primary or a.k.a.) equals any IMDb title, including `title.akas` | Built; ships only after the paired evaluation |
| fuzzy | `jaro_winkler_similarity` above a threshold | Next |

## Testing

- **Data tests:** uniqueness and not-null on every ID, accepted values on match tier, referential integrity between sources, and one IMDb ID per title in the final mapping.
- **Unit tests:** dbt unit tests with mocked inputs check title parsing (articles, years, alternate titles) and the year window that separates remakes.
- **Statistics check:** the McNemar macro is tested against known p-values.
- **Quality gate:** `tests/assert_precision_above_threshold.sql` fails the build if overall precision drops below `min_precision` (default 0.95).

## Evaluating a new tier before shipping it

New tiers find more matches, but they can also find wrong ones. The alternate-title tier is built but switched off in production (`ship_alternate_title_tier: false`) until the evaluation says it helps.

Because every title has a known answer, both versions of the matcher can run on **every** title, so the comparison is paired. That uses the full dataset and avoids the noise of a random split, which is why this project uses a paired test rather than an A/B split.

| Model | What it does |
| --- | --- |
| `eval_tier_comparison_by_title` | Scores each title under the baseline (exact + normalized) and the candidate (baseline + alternate title). |
| `eval_tier_comparison` | Recall gain, precision for both versions, an exact McNemar test on the titles where the versions disagree, and a ship decision. |

Decision rule: ship only if the candidate gets more titles right than the baseline, the gain is significant (`ship_alpha`, default 0.05), and precision stays above `min_precision`.

The McNemar test is plain SQL (`macros/mcnemar.sql`), checked against hand-computed binomial p-values in `tests/assert_mcnemar_macro_accuracy.sql`.

On the 11-row CI fixtures, the tier recovers one extra title ("Seven (a.k.a. Se7en)") with no losses, which is far too few to be significant, so the readout says "do not ship yet." The real run on ~9.7K titles makes the call.

## CI

GitHub Actions runs `dbt build` on every pull request against small hand-made fixtures in `fixtures/` (real titles plus a few invented edge cases). CI never downloads IMDb's full files, which are large and licensed for personal, non-commercial use. Full runs happen locally.

## Run it

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
export DBT_PROFILES_DIR=.

# Quick check on fixtures (what CI runs)
python scripts/load_raw.py --fixtures
dbt build --target ci

# Full run on real data (downloads ~1 GB)
python scripts/load_raw.py
dbt build
```

See results:

```bash
python -c "import duckdb; print(duckdb.connect('data/movies.duckdb').sql('select * from eval_match_quality'))"
```

## Results

Full run: 9,742 MovieLens titles against 920K IMDb films and 5.6M alternate titles (build time ~35s).

| Tier | Matched | Correct | Precision | Recall |
| --- | --- | --- | --- | --- |
| exact | 8,452 | 8,403 | 99.4% | 86.3% |
| normalized | 458 | 446 | 97.4% | 4.6% |
| alternate title | 267 | 260 | 97.4% | 2.7% |
| **overall** | **9,177** | **9,109** | **99.3%** | **93.5%** |

507 MovieLens titles link to IMDb records outside the loaded film types (TV series, shorts, video, or retired IDs), so the ceiling is 9,235 matchable titles. Against that ceiling, recall is 98.6%.

**Alternate-title tier decision:** on the paired evaluation, the tier recovered 260 titles the baseline missed and lost none (exact McNemar p < 0.001). Precision moved from 99.27% to 99.22%, well above the 95% guardrail. Decision: ship (`ship_alternate_title_tier: true`).

## Data

- [MovieLens](https://grouplens.org/datasets/movielens/) `ml-latest-small`, GroupLens Research.
- [IMDb non-commercial datasets](https://developer.imdb.com/non-commercial-datasets/). Information courtesy of IMDb (https://www.imdb.com). Used with permission.
