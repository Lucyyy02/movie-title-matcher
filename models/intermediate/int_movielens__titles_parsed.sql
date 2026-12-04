-- Split a MovieLens title into its parts:
--   "City of Lost Children, The (Cité des enfants perdus, La) (1995)"
--     -> primary_title "The City of Lost Children"
--     -> alt_title     "La Cité des enfants perdus"
--     -> release_year  1995

with source as (
    select movielens_id, raw_title
    from {{ ref('stg_movielens__movies') }}
),

year_split as (
    select
        movielens_id,
        raw_title,
        try_cast(regexp_extract(raw_title, '\((\d{4})\)\s*$', 1) as integer) as release_year,
        trim(regexp_replace(raw_title, '\s*\(\d{4}\)\s*$', ''))             as title_no_year
    from source
),

alt_split as (
    select
        movielens_id,
        raw_title,
        release_year,
        -- A trailing parenthetical (after the year is removed) is an alternate title
        trim(regexp_replace(title_no_year, '\s*\([^()]*\)$', '')) as primary_raw,
        nullif(
            trim(regexp_replace(regexp_extract(title_no_year, '\(([^()]*)\)$', 1), '^a\.k\.a\.\s*', '', 'i')),
            ''
        ) as alt_raw
    from year_split
),

articles_moved as (
    select
        movielens_id,
        raw_title,
        release_year,
        {{ move_trailing_article('primary_raw') }} as primary_title,
        {{ move_trailing_article('alt_raw') }}     as alt_title
    from alt_split
)

select
    movielens_id,
    raw_title,
    primary_title,
    {{ normalize_title('primary_title') }} as title_key,
    alt_title,
    {{ normalize_title('alt_title') }}     as alt_title_key,
    release_year
from articles_moved
