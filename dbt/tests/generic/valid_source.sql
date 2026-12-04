{#
  Chaque ligne porte source = 'real' ou 'simulated', jamais nulle (docs/PROJET.md, section 4.2).
  S'applique à un modèle entier : data_tests: [valid_source]
#}
{% test valid_source(model) %}
select source, count(*) as lignes
from {{ model }}
where source is null or source not in ('real', 'simulated')
group by source
{% endtest %}
