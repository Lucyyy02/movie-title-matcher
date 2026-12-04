-- The McNemar macro must match hand-computed exact binomial p-values.
--   b=0,  c=10 -> 2 * 0.5^10                       = 0.001953125
--   b=2,  c=8  -> 2 * (1 + 10 + 45) / 1024          = 0.109375
--   b=5,  c=5  -> capped at 1
--   b=0,  c=0  -> no disagreements, p = 1
with cases as (
    select 0 as b, 10 as c, 0.001953125 as expected union all
    select 2,      8,      0.109375                 union all
    select 5,      5,      1.0                      union all
    select 0,      0,      1.0
),

computed as (
    select b, c, expected, {{ mcnemar_exact_p('b', 'c') }} as actual
    from cases
)

select *
from computed
where abs(actual - expected) > 1e-9
