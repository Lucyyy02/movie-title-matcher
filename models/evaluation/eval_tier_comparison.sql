-- Should the alternate-title tier ship? One-row readout.
--   recall gain     titles the candidate gets right that the baseline missed (minus the reverse)
--   significance    exact McNemar test on the titles where the two versions disagree
--   guardrail       candidate precision must stay at or above var('min_precision')
-- Ship only if recall improves significantly AND the guardrail holds.

with by_title as (
    select * from {{ ref('eval_tier_comparison_by_title') }}
),

counts as (
    select
        count(*)                                                       as n_titles,
        count(*) filter (where baseline_matched)                       as baseline_matched,
        count(*) filter (where candidate_matched)                      as candidate_matched,
        count(*) filter (where baseline_correct)                       as baseline_correct,
        count(*) filter (where candidate_correct)                      as candidate_correct,
        -- the disagreements McNemar looks at
        count(*) filter (where baseline_correct and not candidate_correct) as only_baseline_correct,
        count(*) filter (where candidate_correct and not baseline_correct) as only_candidate_correct
    from by_title
),

scored as (
    select
        *,
        baseline_correct  / n_titles::double                         as baseline_recall,
        candidate_correct / n_titles::double                         as candidate_recall,
        baseline_correct  / nullif(baseline_matched, 0)::double      as baseline_precision,
        candidate_correct / nullif(candidate_matched, 0)::double     as candidate_precision,
        {{ mcnemar_exact_p('only_baseline_correct', 'only_candidate_correct') }} as p_value
    from counts
)

select
    n_titles,
    round(baseline_recall, 4)                       as baseline_recall,
    round(candidate_recall, 4)                      as candidate_recall,
    round(candidate_recall - baseline_recall, 4)    as recall_gain,
    round(baseline_precision, 4)                    as baseline_precision,
    round(candidate_precision, 4)                   as candidate_precision,
    only_baseline_correct,
    only_candidate_correct,
    round(p_value, 6)                               as p_value,
    case
        when candidate_precision < {{ var('min_precision') }}
            then 'do not ship: precision guardrail failed'
        when only_candidate_correct <= only_baseline_correct
            then 'do not ship: no recall gain'
        when p_value >= {{ var('ship_alpha') }}
            then 'do not ship yet: gain not significant'
        else 'ship'
    end                                             as decision
from scored
