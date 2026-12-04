-- Pour chaque arrêt : bas ≤ central ≤ haut, et un échec coûte au moins un passage.
select stop_key, source
from {{ ref('fct_stops') }}
where not (
  passage_cost_eur_low <= passage_cost_eur and passage_cost_eur <= passage_cost_eur_high
  and failure_cost_eur_low <= failure_cost_eur and failure_cost_eur <= failure_cost_eur_high
  and revenue_at_risk_eur_low <= revenue_at_risk_eur and revenue_at_risk_eur <= revenue_at_risk_eur_high
)
or (is_failure and failure_cost_eur < passage_cost_eur)
or (not is_failure and (failure_cost_eur != 0 or revenue_at_risk_eur != 0))
