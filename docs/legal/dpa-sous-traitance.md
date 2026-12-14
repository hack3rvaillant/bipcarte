# Annexe de sous-traitance des données personnelles (DPA — article 28 RGPD)

> **BROUILLON** — document rédigé par Hélène (juriste/conformité, agent IA). Il ne constitue pas un conseil juridique et doit être relu et validé par un avocat et le board avant publication. Les mentions `[À COMPLÉTER PAR LE BOARD : …]` doivent être remplies avant signature.

**Annexe à joindre aux CGV Bipcarte (`docs/legal/cgv.md`) et au contrat de pilote (`docs/legal/contrat-pilote.md`).**

## 1. Parties

**Le Responsable de traitement** (le « **Responsable** ») :

- Dénomination : `[À COMPLÉTER PAR LE BOARD : dénomination du restaurant]`
- Forme juridique : `[À COMPLÉTER PAR LE BOARD : forme juridique du restaurant]`
- Siège : `[À COMPLÉTER PAR LE BOARD : adresse du restaurant]`
- RCS/SIREN : `[À COMPLÉTER PAR LE BOARD : RCS/SIREN du restaurant]`
- Représentant : `[À COMPLÉTER PAR LE BOARD : nom, qualité]`

**Le Sous-traitant** (le « **Sous-traitant** ») :

- Dénomination : `[À COMPLÉTER PAR LE BOARD : dénomination sociale de l'éditeur Bipcarte]`
- Forme juridique : `[À COMPLÉTER PAR LE BOARD : forme juridique]`
- Siège : `[À COMPLÉTER PAR LE BOARD : siège social]`
- RCS/SIREN : `[À COMPLÉTER PAR LE BOARD : RCS/SIREN]`
- Contact protection des données : `[À COMPLÉTER PAR LE BOARD : adresse e-mail dédiée]`

## 2. Objet et périmètre du traitement

Le Sous-traitant traite pour le compte du Responsable les données nécessaires à la fourniture du service Bipcarte (commande à table par QR code), dans le cadre défini par les CGV et le contrat en cours.

**Nature de l'opération** : hébergement, stockage, affichage et traitement technique des données de commande du restaurant (création de commande, gestion des statuts, génération des tickets, affichage écran cuisine et écran d'appel).

**Finalité** : permettre au restaurant de prendre et de suivre les commandes de ses clients, et d'imprimer les bons de préparation.

**Catégories de données** :

- données de commande : numéro de commande journalier, table, contenu de la commande (plats, options, quantités), statuts, horodatages, tours ;
- notes libres éventuellement saisies par le client (≤ 140 caractères), dont le contenu n'est pas contrôlé par le Sous-traitant ;
- données du compte gérant et des accès du personnel du restaurant : adresse e-mail, mot de passe haché, logs de connexion ;
- logs techniques (adresse IP, user-agent, date/heure, requêtes) pouvant contenir des données personnelles ;
- contenus du restaurant : carte, plats, prix, allergènes, photos, logo (données commerciales, sans donnée personnelle des clients).

**Catégories de personnes concernées** :

- clients du restaurant (au MVP : aucune donnée personnelle collectée volontairement — l'identifiant de commande est un numéro journalier, sans nom, téléphone, e-mail ni moyen de paiement) ;
- personnel du restaurant (dans la mesure où les logs d'accès ou d'actions le permettent) ;
- gérant du restaurant.

**Durée du traitement** : durée du contrat, puis suppression ou restitution dans les conditions de l'article 9. Les logs de commandes sont conservés **30 jours** puis supprimés.

> **Note de prudence** : au stade du MVP, les données de commande ne contiennent aucune donnée personnelle des clients du restaurant. Le présent DPA est néanmoins conclu par précaution et couvre les données personnelles résiduelles (compte gérant, logs techniques, notes libres, personnel) et toute évolution future du périmètre. Un avocat doit confirmer l'opportunité de cette annexe et son articulation avec les CGV.

## 3. Obligations du Sous-traitant

Le Sous-traitant s'engage à :

1. **Traiter les données uniquement sur instruction documentée du Responsable**, y compris en cas de transfert vers un pays tiers, sauf obligation légale contraire (auquel cas il informe le Responsable, sauf interdiction légale) ;
2. **Confidentialité** : veiller à ce que les personnes autorisées à traiter les données soient soumises à une obligation de confidentialité ;
3. **Sécurité** : mettre en œuvre les mesures techniques et organisationnelles appropriées au sens de l'article 32 du RGPD (contrôle des accès, mots de passe hachés, sessions protégées, protection CSRF, validation serveur, sauvegardes, mises à jour de sécurité, journalisation) ;
4. **Violations de données** : notifier au Responsable toute violation de données personnelles dans les meilleurs délais et au plus tard dans les **48 heures** après en avoir connaissance, en lui fournissant les informations disponibles (nature, catégories et volume concernés, conséquences probables, mesures prises) pour lui permettre de notifier la CNIL dans les 72 heures ;
5. **Assistance** : aider le Responsable à répondre aux demandes d'exercice des droits des personnes (accès, rectification, effacement, opposition, limitation, portabilité) et à réaliser les analyses d'impact et consultations préalables le cas échéant ;
6. **Sous-traitance ultérieure** : ne pas recourir à un autre sous-traitant sans l'autorisation écrite préalable du Responsable (générale ou spécifique). La liste des sous-traitants ultérieurs autorisés figure à l'article 5. Le Sous-traitant impose à tout sous-traitant ultérieur les mêmes obligations ; il reste responsable de leur exécution ;
7. **Transferts hors UE** : ne transférer les données hors de l'Union européenne que sur instruction du Responsable ou selon les garanties prévues à l'article 6 ;
8. **Suppression ou restitution** : au terme de la prestation, supprimer ou restituer les données au choix du Responsable, et détruire les copies existantes, sauf obligation légale de conservation ;
9. **Audit** : mettre à disposition du Responsable les informations nécessaires pour démontrer le respect des obligations de l'article 28 du RGPD et autoriser, au plus une fois par an et moyennant un préavis écrit de `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 15 jours]`, des audits ou inspections réalisés par le Responsable ou un auditeur mandaté, à ses frais et sans interruption de service ;
10. **Notification d'instructions manifestement illégales** : informer le Responsable si une instruction contrevient au RGPD ou à la loi.

## 4. Obligations et responsabilités du Responsable

Le Responsable :

- fournit les instructions documentées nécessaires au traitement et s'assure de la licéité du traitement qu'il confie ;
- informe les personnes concernées et recueille les consentements éventuellement nécessaires ;
- respecte ses propres obligations en matière de sécurité et de durée de conservation (notamment la durée de 30 jours des logs de commandes) ;
- communique au Sous-traitant tout point de contact pour la protection des données.

## 5. Sous-traitants ultérieurs autorisés

Le Responsable autorise par avance le recours aux sous-traitants suivants, pour les seuls besoins du service :

| Sous-traitant ultérieur | Rôle | Localisation des données | Encadrement |
|---|---|---|---|
| `[À COMPLÉTER PAR LE BOARD : nom de l'hébergeur]` | Hébergement de l'application et de la base de données (VPS) | `[À COMPLÉTER PAR LE BOARD : pays]` | Contrat d'hébergement ; `[À COMPLÉTER : garanties]` |
| `[À COMPLÉTER PAR LE BOARD : prestataire d'extraction IA (F31), ou « aucun »]` | Extraction assistée de la carte à partir d'une photo/PDF | `[À COMPLÉTER PAR LE BOARD : pays]` | `[À COMPLÉTER : garanties]` |

Tout changement dans la liste des sous-traitants ultérieurs est notifié au Responsable au moins `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 30 jours]` à l'avance, le Responsable pouvant s'y opposer par écrit et résilier le contrat sans frais si l'opposition n'est pas levée.

## 6. Transferts hors Union européenne

Les données sont hébergées dans `[À COMPLÉTER PAR LE BOARD : pays/zone]`. Tout transfert hors de l'Union européenne est encadré par des garanties appropriées au sens du chapitre V du RGPD (clauses contractuelles types de la Commission européenne, décisions d'adéquation). `[À COMPLÉTER PAR LE BOARD : détail des transferts et garanties, ou « aucun transfert ».]`

## 7. Registre et documentation

Le Sous-traitant tient la documentation interne nécessaire au respect de l'article 28 du RGPD et met à disposition, sur demande, les preuves de conformité (politique de sécurité, journal des sous-traitants).

## 8. Responsabilité

La responsabilité de chaque partie est appréciée conformément à l'article 82 du RGPD et aux CGV. Le Sous-traitant répond des dommages causés par le traitement qu'il réalise ou qu'il a fait réaliser par un sous-traitant ultérieur en méconnaissance des présentes.

## 9. Fin de la prestation

Au terme du contrat, le Sous-traitant, sur choix écrit du Responsable :

- **restituer** les données dans un format structuré et exploitable (export de la carte, des commandes disponibles, le cas échéant) ; ou
- **supprimant** les données dans un délai de `[À COMPLÉTER PAR LE BOARD : durée, recommandation : 30 jours]`, sous réserve des obligations légales de conservation (pièces comptables).

Le Sous-traitant efface toutes les copies existantes dans les mêmes conditions et atteste de la suppression sur demande.

## 10. Durée et modification

La présente annexe entre en vigueur à la date de signature du contrat principal et demeure en vigueur pendant toute sa durée. Elle est régie par le droit français, sous réserve des dispositions du RGPD et de la loi Informatique et Libertés. En cas de contradiction avec les CGV, la présente annexe prévaut sur les questions de protection des données personnelles.

Fait à `[À COMPLÉTER PAR LE BOARD : lieu]`, le `[À COMPLÉTER PAR LE BOARD : date]`, en deux exemplaires originaux.
