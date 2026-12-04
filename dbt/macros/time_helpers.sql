{# "HH:MM" → minutes depuis minuit ; nul si la valeur est vide ou mal formée. #}
{% macro hhmm_to_min(column) -%}
  (safe_cast(split({{ column }}, ':')[safe_offset(0)] as int64) * 60
   + safe_cast(split({{ column }}, ':')[safe_offset(1)] as int64))
{%- endmacro %}

{# Tranche de 30 minutes (0 = 00:00-00:30 … 47 = 23:30-24:00). Les heures après minuit reviennent sur 0-47. #}
{% macro slot_id(minutes) -%}
  mod(div({{ minutes }}, 30), 48)
{%- endmacro %}

{# Jour de semaine, 1 = lundi … 7 = dimanche (BigQuery compte 1 = dimanche). #}
{% macro iso_weekday(day) -%}
  mod(extract(dayofweek from {{ day }}) + 5, 7) + 1
{%- endmacro %}
