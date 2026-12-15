# Extraction des KPI d'un restaurant pilote sur une semaine, sans PII (COM-136).
#
# Usage :
#   bin/rails runner pilotage/scripts/extraction_kpi.rb <restaurant_id> <AAAA-MM-JJ>
#
# <AAAA-MM-JJ> est le lundi de la semaine couverte (heure de Paris, 00:00).
# Sortie : un JSON sur stdout avec commandes_semaine, commandes_qr, commandes_staff,
# panier_moyen_eur, temps_preparation_median_min, adoption_salle_pct.

require "json"

restaurant_id = Integer(ARGV.fetch(0))
lundi = Date.iso8601(ARGV.fetch(1))
debut = lundi.in_time_zone("Europe/Paris").beginning_of_day

conn = ActiveRecord::Base.connection
params = { restaurant_id: restaurant_id, debut: debut }

requetes = {
  commandes: <<~SQL,
    SELECT count(*) AS commandes_semaine,
           count(*) FILTER (WHERE NOT prise_staff) AS commandes_qr,
           count(*) FILTER (WHERE prise_staff) AS commandes_staff
    FROM (
      SELECT EXISTS (
               SELECT 1 FROM order_events e
               WHERE e.order_id = o.id AND e.actor = 'staff' AND e.from_status IS NULL
             ) AS prise_staff
      FROM orders o
      WHERE o.restaurant_id = :restaurant_id
        AND o.created_at >= CAST(:debut AS timestamptz)
        AND o.created_at < CAST(:debut AS timestamptz) + interval '7 days'
    ) commandes
  SQL
  panier_moyen: <<~SQL,
    SELECT round(
      (SELECT sum(i.unit_price_cents * i.qty)
         FROM order_items i JOIN order_rounds r ON r.id = i.round_id
         JOIN orders o ON o.id = r.order_id
        WHERE o.restaurant_id = :restaurant_id
          AND o.created_at >= CAST(:debut AS timestamptz)
          AND o.created_at < CAST(:debut AS timestamptz) + interval '7 days')
      / 100.0 / NULLIF(count(*), 0), 2) AS panier_moyen_eur
    FROM orders o
    WHERE o.restaurant_id = :restaurant_id
      AND o.created_at >= CAST(:debut AS timestamptz)
      AND o.created_at < CAST(:debut AS timestamptz) + interval '7 days'
  SQL
  temps_median: <<~SQL,
    SELECT round(percentile_cont(0.5) WITHIN GROUP (
             ORDER BY EXTRACT(EPOCH FROM (p.ready_at - o.created_at)) / 60.0)::numeric, 1) AS temps_preparation_median_min
    FROM orders o
    JOIN LATERAL (
      SELECT min(e.created_at) AS ready_at FROM order_events e
      WHERE e.order_id = o.id AND e.to_status = 'ready'
    ) p ON true
    WHERE o.restaurant_id = :restaurant_id
      AND o.created_at >= CAST(:debut AS timestamptz)
      AND o.created_at < CAST(:debut AS timestamptz) + interval '7 days'
      AND p.ready_at IS NOT NULL
  SQL
  adoption_salle: <<~SQL
    SELECT round(100.0 * count(DISTINCT o.table_id) FILTER (
                   WHERE o.created_at >= CAST(:debut AS timestamptz)
                     AND o.created_at < CAST(:debut AS timestamptz) + interval '7 days')
                 / NULLIF((SELECT count(*) FROM tables t
                            WHERE t.restaurant_id = :restaurant_id AND t.active), 0), 1) AS adoption_salle_pct
    FROM orders o
    JOIN tables t ON t.id = o.table_id
    WHERE t.restaurant_id = :restaurant_id AND t.active
  SQL
}

resultat = { restaurant_id: restaurant_id, semaine_du: lundi.iso8601 }
requetes.each do |cle, sql|
  ligne = conn.exec_query(ActiveRecord::Base.sanitize_sql_array([ sql, params ])).first || {}
  resultat.merge!(ligne.transform_keys(&:to_sym))
end

puts JSON.pretty_generate(resultat)
