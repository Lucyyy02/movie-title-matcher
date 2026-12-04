select
    cast(movieId as integer) as movielens_id,
    trim(title)              as raw_title,
    genres
from {{ source('raw', 'movielens_movies') }}
