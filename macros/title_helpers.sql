{#
  Title helpers shared by the MovieLens and IMDb sides.
  MovieLens writes leading articles at the end ("Matrix, The"); IMDb writes them
  at the front ("The Matrix"). Both sides end up in the same normalized form.
#}

{% macro move_trailing_article(column) -%}
    regexp_replace(
        regexp_replace(
            {{ column }},
            '^(.+), (The|A|An|La|Le|Les|L''|Il|Lo|Gli|Die|Der|Das|El|Los|Las|O|Os|As|Un|Une|Una|Uno|Det|Den|De|Het|Een)$',
            '\2 \1',
            'i'
        ),
        '^(L'') ',
        '\1',
        'i'
    )
{%- endmacro %}

{% macro normalize_title(column) -%}
    nullif(
        trim(
            regexp_replace(
                lower(strip_accents(replace({{ column }}, '&', ' and '))),
                '[^a-z0-9]+',
                ' ',
                'g'
            )
        ),
        ''
    )
{%- endmacro %}
