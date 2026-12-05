-- La couche publique ne contient que du simulé, et aucun groupe de moins de 5 espaces.
select 'fct_stops' as model, source, null as org_count from {{ ref('pub_fct_stops') }} where source != 'simulated'
union all
select 'dim_org', source, null from {{ ref('pub_dim_org') }} where source != 'simulated'
union all
select 'fct_feedback', source, null from {{ ref('pub_fct_feedback') }} where source != 'simulated'
union all
select 'kpi_failure_cost_monthly', source, org_count from {{ ref('pub_kpi_failure_cost_monthly') }}
where source != 'simulated' or org_count < {{ var('min_orgs_publishable') }}
union all
select 'kpi_absence_by_slot', source, org_count from {{ ref('pub_kpi_absence_by_slot') }}
where source != 'simulated' or org_count < {{ var('min_orgs_publishable') }}
union all
select 'fct_product_events', source, null from {{ ref('pub_fct_product_events') }} where source != 'simulated'
union all
select 'kpi_product_weekly', source, orgs_publishing from {{ ref('pub_kpi_product_weekly') }}
where source != 'simulated' or orgs_publishing < {{ var('min_orgs_publishable') }}
union all
select 'kpi_retention_cohort', source, cohort_size from {{ ref('pub_kpi_retention_cohort') }}
where source != 'simulated' or cohort_size < {{ var('min_orgs_publishable') }}
