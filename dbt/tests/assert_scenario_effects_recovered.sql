{{ config(severity='warn') }}
-- Contrôle de cohérence sur le simulé : l'entrepôt doit retrouver les effets injectés par le
-- simulateur (simulator/scenario.yaml, section absence). Les attentes sont écrites ici à la main :
-- les modèles, eux, ne lisent jamais le scénario.
--   1. soins à domicile : taux d'absence le plus bas de tous les métiers (effet −1,2) ;
--   2. fleuriste au-dessus de boulangerie (+0,35 contre 0) ;
--   3. midi (11 h 30 - 14 h) au-dessus d'avant 8 h (+0,9 contre −0,4) ;
--   4. arrivée prévue hors créneau au-dessus des arrêts à l'heure dans leur créneau (+1,1).
-- Une ligne renvoyée = une attente non retrouvée.
with s as (
  select f.*, d.day_part
  from {{ ref('fct_stops') }} as f
  inner join {{ ref('dim_slot') }} as d using (slot_id)
  where f.source = 'simulated' and f.is_statued
),

by_metier as (
  select metier, safe_divide(countif(is_absence), count(*)) as rate
  from s
  group by metier
  having count(*) >= 500
),

checks as (
  select '1. soins à domicile le plus bas' as attente,
    (select rate from by_metier where metier = 'sante_domicile') <= (select min(rate) from by_metier) as ok
  union all
  select '2. fleuriste > boulangerie',
    (select rate from by_metier where metier = 'fleuriste') > (select rate from by_metier where metier = 'boulangerie')
  union all
  select '3. midi > avant 8 h',
    safe_divide(countif(is_absence and day_part like '3.%'), countif(day_part like '3.%'))
      > safe_divide(countif(is_absence and day_part like '1.%'), countif(day_part like '1.%'))
  from s
  union all
  select '4. hors créneau > dans le créneau',
    safe_divide(countif(is_absence and is_planned_late), countif(is_planned_late))
      > safe_divide(countif(is_absence and has_time_window and not is_planned_late), countif(has_time_window and not is_planned_late))
  from s
)

select attente
from checks
where ok is not true
