-- Final mapping: at most one IMDb ID per MovieLens title, and each IMDb ID used at most once.
-- Uses tiers 1-2 by default; tier 3 (alternate_title) only when var('ship_alternate_title_tier').
-- Step 1: for each MovieLens title, keep its best candidate (strongest tier, closest year).
-- Step 2: if two MovieLens titles claim the same IMDb ID, keep the stronger claim;
--         the weaker title is left unmatched rather than mapped to a duplicate.

with candidates as (
    select
        *,
        count(*) over (partition by movielens_id) as n_candidates
    from {{ ref('int_title_match_candidates') }}
    where method_rank <= {{ 3 if var('ship_alternate_title_tier') else 2 }}
),

best_per_title as (
    select *
    from candidates
    qualify row_number() over (
        partition by movielens_id
        order by method_rank, year_diff, imdb_id
    ) = 1
),

one_title_per_imdb_id as (
    select *
    from best_per_title
    qualify row_number() over (
        partition by imdb_id
        order by method_rank, year_diff, n_candidates, movielens_id
    ) = 1
)

select
    movielens_id,
    imdb_id,
    match_method,
    year_diff,
    n_candidates,
    n_candidates > 1 as is_ambiguous
from one_title_per_imdb_id
