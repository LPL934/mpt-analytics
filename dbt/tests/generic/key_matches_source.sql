{#
  Une clé simulée commence par « sim_ », une clé réelle jamais (c'est un HMAC hexadécimal).
  Ce test empêche une ligne simulée de passer pour réelle, et inversement.
#}
{% test key_matches_source(model, column_name) %}
select {{ column_name }} as cle, source
from {{ model }}
where {{ column_name }} is not null
  and (
    (source = 'simulated' and not starts_with({{ column_name }}, 'sim_'))
    or (source = 'real' and starts_with({{ column_name }}, 'sim_'))
  )
{% endtest %}
