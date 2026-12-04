{#
  Réunit une table brute simulée et sa jumelle réelle.
  Le réel n'est lu qu'en production : en développement et en CI, seul le simulé est utilisé,
  ce qui permet de donner au compte claude-dev un accès sans aucun droit sur raw_real.
  Les deux tables sont créées depuis le même contrat (scripts/raw_ddl.py) : mêmes colonnes,
  même ordre, d'où un UNION ALL par position.
#}
{% macro include_real() -%}
  {{ return(var('include_real', target.name == 'prod')) }}
{%- endmacro %}

{% macro union_raw(table) -%}
  select * from {{ source('raw_simulated', table) }}
  {%- if include_real() %}
  union all
  select * from {{ source('raw_real', table) }}
  {%- endif %}
{%- endmacro %}
