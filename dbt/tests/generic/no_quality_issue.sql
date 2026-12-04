{# Avertit quand la couche staging a dû écarter des lignes (doublons, orphelins). #}
{% test no_quality_issue(model) %}
select source, issue, row_count
from {{ model }}
where row_count > 0
{% endtest %}
