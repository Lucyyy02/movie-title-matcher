-- Fails the build if overall match precision drops below var('min_precision').
-- Guards against a matching change that quietly adds wrong matches.
select *
from {{ ref('eval_match_quality') }}
where match_method = 'overall'
  and precision < {{ var('min_precision') }}
