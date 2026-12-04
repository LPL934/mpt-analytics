-- Volet 1 « où et quand » : taux d'absence et coût des échecs par tranche de 30 min × jour de semaine,
-- par source et métier (plus une ligne metier = 'tous'). Toute la période disponible.
with base as (
  select s.*, d.weekday_num
  from {{ ref('fct_stops') }} as s
  inner join {{ ref('dim_date') }} as d on d.date_day = s.route_date
  where s.slot_id is not null
),

grouped as (
  {% for level in ['metier', 'tous'] %}
  select
    source,
    {% if level == 'metier' %}metier,{% else %}'tous' as metier,{% endif %}
    weekday_num,
    slot_id,
    {{ failure_aggregates() }}
  from base
  group by source, weekday_num, slot_id{% if level == 'metier' %}, metier{% endif %}
  {% if not loop.last %}union all{% endif %}
  {% endfor %}
)

select
  *,
  safe_divide(absences, stops_statued) as absence_rate_by_slot,
  safe_divide(failures, stops_statued) as failure_rate,
  {{ is_publishable() }} as is_publishable
from grouped
