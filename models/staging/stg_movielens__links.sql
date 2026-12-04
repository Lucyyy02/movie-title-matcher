-- MovieLens stores IMDb IDs as bare numbers ("114709"); rebuild the "tt0114709" form.
select
    cast(movieId as integer)                 as movielens_id,
    'tt' || lpad(trim(imdbId), 7, '0')       as imdb_id,
    try_cast(nullif(trim(tmdbId), '') as integer) as tmdb_id
from {{ source('raw', 'movielens_links') }}
where nullif(trim(imdbId), '') is not null
