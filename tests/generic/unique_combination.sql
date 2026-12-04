{#
  Fails when any combination of the given columns appears more than once.
  (A small stand-in for dbt_utils.unique_combination_of_columns, so the project
  needs no packages.)
#}
{% test unique_combination_of_columns(model, columns) %}
select {{ columns | join(', ') }}, count(*) as n_rows
from {{ model }}
group by {{ columns | join(', ') }}
having count(*) > 1
{% endtest %}
