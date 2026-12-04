-- One row per (IMDb film, title variant). Primary and original titles both count
-- as matchable names, so "Amélie" and "Le fabuleux destin d'Amélie Poulain" both appear.

with films as (
    select *
    from {{ ref('stg_imdb__titles') }}
    where title_type in (
        {%- for t in var('imdb_film_types') %}'{{ t }}'{% if not loop.last %}, {% endif %}{% endfor -%}
    )
),

variants as (
    select imdb_id, 'primary' as title_source, primary_title as title, start_year
    from films

    union all

    select imdb_id, 'original' as title_source, original_title as title, start_year
    from films
    where original_title is distinct from primary_title
)

select
    imdb_id,
    title_source,
    title,
    {{ normalize_title('title') }} as title_key,
    start_year
from variants
where title is not null
