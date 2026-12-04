-- Run two versions of the matcher on EVERY title and record whether each got it right.
--   baseline:  production tiers (exact + normalized)
--   candidate: baseline + alternate_title tier
-- Every title is scored by both versions, so the comparison is paired:
-- no random split, and the full dataset is used.

with candidates as (
    select * from {{ ref('int_title_match_candidates') }}
),

baseline as (
    select movielens_id, imdb_id
    from candidates
    where method_rank <= 2
    qualify row_number() over (
        partition by movielens_id order by method_rank, year_diff, imdb_id
    ) = 1
),

candidate as (
    select movielens_id, imdb_id, match_method
    from candidates
    where method_rank <= 3
    qualify row_number() over (
        partition by movielens_id order by method_rank, year_diff, imdb_id
    ) = 1
),

truth as (
    select movielens_id, imdb_id as true_imdb_id
    from {{ ref('stg_movielens__links') }}
)

select
    t.movielens_id,
    t.true_imdb_id,
    b.imdb_id                                   as baseline_imdb_id,
    c.imdb_id                                   as candidate_imdb_id,
    c.match_method                              as candidate_method,
    b.imdb_id is not null                       as baseline_matched,
    c.imdb_id is not null                       as candidate_matched,
    coalesce(b.imdb_id = t.true_imdb_id, false) as baseline_correct,
    coalesce(c.imdb_id = t.true_imdb_id, false) as candidate_correct
from truth t
left join baseline b using (movielens_id)
left join candidate c using (movielens_id)
