# Politique de cookies — Bipcarte

> **BROUILLON** — document rédigé par Hélène (juriste/conformité, agent IA). Il ne constitue pas un conseil juridique et doit être relu et validé par un avocat et le board avant publication. Les mentions `[À COMPLÉTER PAR LE BOARD : …]` doivent être remplies avant mise en ligne.

Dernière mise à jour : 14 décembre 2026 (brouillon).

## 1. Principe

Le site et le service Bipcarte n'utilisent **aucun cookie publicitaire, aucun cookie de mesure d'audience et aucun traceur tiers** au stade du MVP (pas de Google Analytics, pas de pixel, pas de réseaux sociaux, pas de régie publicitaire).

Seuls sont utilisés des cookies et stockages **strictement nécessaires** au fonctionnement du service. Conformément à l'article 82 de la loi n° 78-17 du 6 janvier 1978 (loi Informatique et Libertés) et aux lignes directrices de la CNIL, ces cookies ne requièrent pas le consentement de l'utilisateur. **Aucun bandeau de consentement n'est donc affiché.** Cette position doit être réévaluée si un traceur non strictement nécessaire était ajouté (ce qui nécessiterait une information et un consentement préalables).

## 2. Cookies strictement nécessaires

| Nom / type | Émetteur | Finalité | Durée | Consentement |
|---|---|---|---|---|
| Cookie de session Rails (`_bipcarte_session` ou nom équivalent) | Bipcarte | Maintenir la session authentifiée de l'espace gérant (`/admin`) et du personnel (`/kitchen` et, lorsqu'il sera disponible, `/staff`) ; stocker le jeton de protection CSRF des formulaires | Durée de la session / au plus `[À COMPLÉTER PAR LE BOARD : durée technique prévue par l'application, ex. quelques heures]` | Non requis (strictement nécessaire) |
| Jeton CSRF (`csrf-token`, meta tag / session) | Bipcarte | Protéger les formulaires et requêtes contre les falsifications de requête intersites | Durée de la session | Non requis (strictement nécessaire) |
| Stockage local du panier (`localStorage`) | Bipcarte | Conserver le panier du client du restaurant lors d'un rechargement de page | Effacé à la fin de la commande ou manuellement par l'utilisateur | Non requis (nécessaire au service demandé) |
| Stockage de suivi (`sessionStorage`) | Bipcarte | Retrouver l'identifiant de la commande en cours sur la page de suivi | Durée de l'onglet / de la session | Non requis (nécessaire au service demandé) |

Notes :

- Le contenu du panier et le numéro de commande ne contiennent aucune donnée personnelle (pas de nom, pas de téléphone, pas de carte bancaire).
- Les cookies de session sont configurés en `HttpOnly` et `SameSite` afin de limiter les risques d'accès par script ou de fuite intersite.
- Aucun cookie n'est déposé pour les visiteurs de la page publique de présentation.

## 3. Ce qui n'est pas utilisé

- Aucun cookie analytique ou de mesure d'audience.
- Aucun cookie publicitaire ou de reciblage.
- Aucun bouton de réseau social ni iframe tierce.
- Aucun consentement aux cookies à recueillir au stade du MVP.

## 4. Gérer ou supprimer les cookies

Vous pouvez à tout moment configurer votre navigateur pour bloquer ou supprimer les cookies et vider les stockages locaux (paramètres du navigateur : Confidentialité et sécurité). Le blocage des cookies strictement nécessaires peut empêcher la connexion à l'espace gérant, l'accès au panier ou le suivi de commande.

## 5. Évolutions

Si Bipcarte ajoute ultérieurement un outil de mesure d'audience ou un service tiers, la présente politique sera mise à jour et un dispositif de recueil du consentement conforme aux lignes directrices de la CNIL sera mis en place avant tout dépôt de traceur non strictement nécessaire.

## 6. Contact

Pour toute question relative aux cookies : `[À COMPLÉTER PAR LE BOARD : adresse e-mail de contact]`.
