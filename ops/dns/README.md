# DNS — bipcarte.fr

Fichier de zone : [`bipcarte.fr.zone`](./bipcarte.fr.zone) (format BIND, à saisir ou importer chez Hostinger).
Cible : VPS `187.124.40.70` (prod : Kamal `config/deploy.yml` ; staging : destination `staging`).

## Enregistrements à créer dans Hostinger

hPanel → **Domaines** → `bipcarte.fr` → **Serveurs DNS / Zone DNS**.
Les serveurs DNS du domaine doivent être ceux d'Hostinger (`ns1.dns-parking.com`, `ns2.dns-parking.com`) pour que cette zone soit utilisée.

| Nom (Hostinger) | Type | TTL | Valeur |
|---|---|---|---|
| `@` | A | 300 | `187.124.40.70` |
| `www` | A | 300 | `187.124.40.70` |
| `staging` | A | 300 | `187.124.40.70` |
| `@` | CAA | 300 | `0 issue "letsencrypt.org"` |

Notes Hostinger :
- Supprimer/remplacer l'enregistrement par défaut `@` / `www` de parking (`A` 195.x ou `CNAME` vers parking) s'il existe.
- Ne pas toucher aux enregistrements `MX`/`TXT` déjà présents (il n'y a pas besoin de messagerie pour le projet).
- Le `www` sera redirigé vers l'apex côté Rails/Kamal ; `staging` servira au staging protégé par HTTP Basic.

## Vérification une fois posé

```bash
dig +short A bipcarte.fr          # -> 187.124.40.70
dig +short A www.bipcarte.fr      # -> 187.124.40.70
dig +short A staging.bipcarte.fr  # -> 187.124.40.70
```

Puis côté Kamal : `proxy.host: bipcarte.fr` (prod) et `staging.bipcarte.fr` (destination `staging`), TLS Let's Encrypt automatique.
