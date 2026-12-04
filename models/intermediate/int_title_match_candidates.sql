-- Every plausible (MovieLens, IMDb) pair, tagged with the strongest tier that found it.
-- Tiers, strongest first:
--   1. exact       display title identical and same release year
--   2. normalized       normalized title identical, release year within var('year_tolerance')
--   3. alternate_title  any MovieLens title (primary or alternate) equals any IMDb title,
--                       including IMDb alternate titles (akas), year within tolerance
-- Tier 3 is generated here but only used in production when var('ship_alternate_title_tier')
-- is true. models/evaluation/eval_tier_comparison decides whether it should ship.
-- Next step adds: fuzzy tier (jaro_winkler).

with movielens as (
    select movielens_id, primary_title, title_key, alt_title_key, release_year
    from {{ ref('int_movielens__titles_parsed') }}
    where title_key is not null
),

imdb as (
    select imdb_id, title, title_key, start_year
    from {{ ref('int_imdb__titles_keyed') }}
),

exact_matches as (
    select
        m.movielens_id,
        i.imdb_id,
        'exact' as match_method,
        1       as method_rank,
        0       as year_diff
    from movielens m
    join imdb i
        on m.primary_title = i.title
       and m.release_year = i.start_year
),

normalized_matches as (
    select
        m.movielens_id,
        i.imdb_id,
        'normalized'                          as match_method,
        2                                     as method_rank,
        abs(m.release_year - i.start_year)    as year_diff
    from movielens m
    join imdb i
        on m.title_key = i.title_key
       and abs(m.release_year - i.start_year) <= {{ var('year_tolerance') }}
),

imdb_all_titles as (
    select imdb_id, title_key, start_year from imdb
    union
    select imdb_id, title_key, start_year from {{ ref('int_imdb__akas_keyed') }}
),

alternate_title_matches as (
    select
        m.movielens_id,
        i.imdb_id,
        'alternate_title'                     as match_method,
        3                                     as method_rank,
        abs(m.release_year - i.start_year)    as year_diff
    from movielens m
    join imdb_all_titles i
        on (i.title_key = m.title_key or i.title_key = m.alt_title_key)
       and abs(m.release_year - i.start_year) <= {{ var('year_tolerance') }}
),

all_candidates as (
    select * from exact_matches
    union all
    select * from normalized_matches
    union all
    select * from alternate_title_matches
)

-- Keep one row per pair: the strongest tier that found it
select movielens_id, imdb_id, match_method, method_rank, year_diff
from all_candidates
qualify row_number() over (
    partition by movielens_id, imdb_id
    order by method_rank, year_diff
) = 1
