-- Score the matcher against MovieLens' own IMDb links (ground truth).
--   precision = correct / matched      (when we match, how often are we right?)
--   recall    = correct / all titles   (how much of the catalog do we get right?)
--   coverage  = matched / all titles   (how much of the catalog do we match at all?)

with truth as (
    select movielens_id, imdb_id as true_imdb_id
    from {{ ref('stg_movielens__links') }}
),

scored as (
    select
        t.movielens_id,
        m.match_method,
        m.imdb_id is not null          as is_matched,
        m.imdb_id = t.true_imdb_id     as is_correct
    from truth t
    left join {{ ref('fct_title_matches') }} m using (movielens_id)
),

totals as (
    select count(*) as n_titles from scored
),

by_method as (
    select
        match_method,
        count(*)                                   as n_matched,
        count(*) filter (where is_correct)         as n_correct
    from scored
    where is_matched
    group by match_method

    union all

    select
        'overall',
        count(*) filter (where is_matched),
        count(*) filter (where is_correct)
    from scored
)

select
    b.match_method,
    b.n_matched,
    b.n_correct,
    t.n_titles,
    round(b.n_correct / nullif(b.n_matched, 0), 4) as precision,
    round(b.n_correct / t.n_titles, 4)             as recall,
    round(b.n_matched / t.n_titles, 4)             as coverage
from by_method b
cross join totals t
order by case b.match_method when 'overall' then 99 else 0 end, b.match_method
