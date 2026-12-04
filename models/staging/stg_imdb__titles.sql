select
    tconst                              as imdb_id,
    titleType                           as title_type,
    primaryTitle                        as primary_title,
    originalTitle                       as original_title,
    try_cast(isAdult as integer) = 1    as is_adult,
    try_cast(startYear as integer)      as start_year,
    try_cast(runtimeMinutes as integer) as runtime_minutes,
    genres
from {{ source('raw', 'imdb_title_basics') }}
