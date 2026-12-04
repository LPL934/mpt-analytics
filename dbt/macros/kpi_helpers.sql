{#
  Agrégats partagés par les tables de KPI : compteurs (numérateurs et dénominateurs, pour que
  Power BI puisse ré-agréger sans erreur) et montants en trois scénarios.
#}
{% macro failure_aggregates() -%}
  count(*) as stops_published,
  countif(is_statued) as stops_statued,
  countif(is_failure) as failures,
  countif(is_absence) as absences,
  countif(is_failure and is_planned_late) as planned_late_failures,
  sum(failure_cost_eur_low) as failure_cost_eur_low,
  sum(failure_cost_eur) as failure_cost_eur,
  sum(failure_cost_eur_high) as failure_cost_eur_high,
  sum(revenue_at_risk_eur_low) as revenue_at_risk_eur_low,
  sum(revenue_at_risk_eur) as revenue_at_risk_eur,
  sum(revenue_at_risk_eur_high) as revenue_at_risk_eur_high,
  count(distinct org_key) as org_count
{%- endmacro %}

{# Groupe publiable : au moins var('min_orgs_publishable') espaces distincts (règle RGPD). #}
{% macro is_publishable(org_count='org_count') -%}
  {{ org_count }} >= {{ var('min_orgs_publishable') }}
{%- endmacro %}
