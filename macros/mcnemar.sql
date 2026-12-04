{#
  Exact McNemar test p-value (two-sided).

  Compares two methods run on the SAME items. Only items where the methods disagree count:
    b = items method A got right and method B got wrong
    c = items method B got right and method A got wrong
  If the methods are equally good, each disagreement is a coin flip, so
  p = 2 * P(X <= min(b, c)) for X ~ Binomial(b + c, 0.5), capped at 1.

  Uses log-gamma for the binomial coefficients so it stays stable for thousands of items.
#}
{% macro mcnemar_exact_p(b, c) -%}
    (
        select least(
            1.0,
            2.0 * sum(exp(
                lgamma(({{ b }}) + ({{ c }}) + 1)
                - lgamma(k + 1)
                - lgamma(({{ b }}) + ({{ c }}) - k + 1)
                + (({{ b }}) + ({{ c }})) * ln(0.5)
            ))
        )
        from range(0, 1000001) as r(k)
        where k <= least({{ b }}, {{ c }})
    )
{%- endmacro %}
