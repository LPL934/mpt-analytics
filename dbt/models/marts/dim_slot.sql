-- Tranches de 30 minutes de l'heure d'arrivée prévue, et moment de la journée.
select
  slot_id,
  slot_id * 30 as slot_start_min,
  format('%02d:%02d-%02d:%02d', div(slot_id * 30, 60), mod(slot_id * 30, 60),
         div(slot_id * 30 + 30, 60), mod(slot_id * 30 + 30, 60)) as slot_label,
  case
    when slot_id < 16 then '1. avant 8 h'
    when slot_id < 23 then '2. matinée (8 h - 11 h 30)'
    when slot_id < 28 then '3. midi (11 h 30 - 14 h)'
    when slot_id < 35 then '4. après-midi (14 h - 17 h 30)'
    else '5. soir (après 17 h 30)'
  end as day_part
from unnest(generate_array(0, 47)) as slot_id
