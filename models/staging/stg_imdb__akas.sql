select
    titleId                                as imdb_id,
    try_cast(ordering as integer)          as ordering,
    title                                  as aka_title,
    region,
    language,
    types,
    attributes,
    try_cast(isOriginalTitle as integer) = 1 as is_original_title
from {{ source('raw', 'imdb_title_akas') }}
