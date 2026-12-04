{#
  Choisit le dataset BigQuery d'un modèle.
  En production : le nom de la couche tel quel (staging, marts…).
  Ailleurs : préfixé par la cible (dev_staging, dev_marts…), pour ne jamais écraser la production.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
  {%- set layer = custom_schema_name | trim if custom_schema_name else 'staging' -%}
  {%- if target.name == 'prod' -%}
    {{ layer }}
  {%- else -%}
    {{ target.schema }}_{{ layer }}
  {%- endif -%}
{%- endmacro %}
