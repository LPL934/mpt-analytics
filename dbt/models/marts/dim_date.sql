-- Calendrier : un jour par ligne, de 2025 à 2029, avec jours fériés et fêtes commerciales.
with days as (
  select day
  from unnest(generate_date_array('2025-01-01', '2029-12-31')) as day
),

events as (
  select
    event_date,
    string_agg(if(type = 'ferie', libelle, null)) as holiday_label,
    string_agg(if(type = 'commercial', libelle, null)) as commercial_event
  from {{ ref('cal_evenements') }}
  group by event_date
)

select
  d.day as date_day,
  extract(year from d.day) as year,
  date_trunc(d.day, month) as month_start,
  format_date('%Y-%m', d.day) as year_month,
  extract(isoweek from d.day) as iso_week,
  date_trunc(d.day, isoweek) as week_start,
  {{ iso_weekday('d.day') }} as weekday_num,
  ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'][offset({{ iso_weekday('d.day') }} - 1)] as weekday_label,
  {{ iso_weekday('d.day') }} >= 6 as is_weekend,
  e.holiday_label is not null as is_holiday,
  e.holiday_label,
  e.commercial_event
from days as d
left join events as e on e.event_date = d.day
