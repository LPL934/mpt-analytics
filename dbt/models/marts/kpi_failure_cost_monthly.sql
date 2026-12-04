-- Volet 1 « chiffrer » : coût des livraisons ratées par mois, source et métier.
-- Une ligne metier = 'tous' par mois et par source donne le total, tous métiers confondus.
-- Noms des KPI : docs/kpi.md.
with base as (
  select s.*, d.month_start
  from {{ ref('fct_stops') }} as s
  inner join {{ ref('dim_date') }} as d on d.date_day = s.route_date
),

grouped as (
  {% for level in ['metier', 'tous'] %}
  select
    month_start,
    source,
    {% if level == 'metier' %}metier, famille,{% else %}'tous' as metier, 'tous' as famille,{% endif %}
    {{ failure_aggregates() }}
  from base
  group by month_start, source{% if level == 'metier' %}, metier, famille{% endif %}
  {% if not loop.last %}union all{% endif %}
  {% endfor %}
)

select
  *,
  safe_divide(failures, stops_statued) as failure_rate,
  safe_divide(absences, stops_statued) as absence_rate,
  safe_divide(failure_cost_eur_low, failures) as failure_unit_cost_eur_low,
  safe_divide(failure_cost_eur, failures) as failure_unit_cost_eur,
  safe_divide(failure_cost_eur_high, failures) as failure_unit_cost_eur_high,
  safe_divide(failure_cost_eur_low, org_count) as failure_cost_per_org_month_eur_low,
  safe_divide(failure_cost_eur, org_count) as failure_cost_per_org_month_eur,
  safe_divide(failure_cost_eur_high, org_count) as failure_cost_per_org_month_eur_high,
  safe_divide(planned_late_failures, failures) as planned_late_failure_share,
  safe_divide(stops_statued, stops_published) as status_coverage_rate,
  {{ is_publishable() }} as is_publishable
from grouped
