-- IMDb alternate titles (regional and translated names) for the films we match against,
-- normalized to the same key as primary titles. "The Spanish Apartment" -> "the spanish apartment".

with films as (
    select distinct imdb_id, start_year
    from {{ ref('int_imdb__titles_keyed') }}
),

akas as (
    select
        a.imdb_id,
        {{ normalize_title('a.aka_title') }} as title_key,
        f.start_year
    from {{ ref('stg_imdb__akas') }} a
    join films f using (imdb_id)
)

select distinct imdb_id, title_key, start_year
from akas
where title_key is not null
