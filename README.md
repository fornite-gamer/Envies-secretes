# Envies secrètes

Tes fantasmes, entre mecs consentants.

Application mobile française de rencontres entre hommes adultes (18 ans et plus), avec profils modérés avant publication, envies, limites, discrétion et visibilité seulement après un match si le membre le choisit.

- Aucune adresse exacte
- Aucune prostitution ne sera acceptée : tout compte qui offre ou demande des services sexuels payants ou d’escorte sera exclu automatiquement. La règle est affichée clairement sur la première page, avant connexion ou inscription, puis reprise à l’inscription, dans le profil et dans les rappels de modération Admin. L’application ne détecte pas automatiquement ces offres : l’exclusion se fait par modération, signalement, refus du profil ou suspension du membre
- Photo publique : visage du membre clairement visible obligatoire et aucune nudité, vérifiés par la modération humaine avant approbation (aucune détection automatique)
- Consentement et respect des limites obligatoires
- Comptes et profils dans un projet Supabase séparé
- Découverte réservée aux profils approuvés
- Recherche des membres pour tous les membres approuvés : orientation/identité recherchée (Homme, Femme trans, Non-binaire, Gay, Bi, Trans, Queer, Hétéro), tranche d’âge et distance maximale; l’orientation masquée n’est jamais révélée par un filtre
- Distance approximative avec 3 méthodes optionnelles et combinables : ville approximative, 3 premiers caractères du code postal canadien, et/ou position du téléphone arrondie à 1 décimale après un geste explicite; aucun service externe de géocodage, aucune adresse exacte, aucun code postal complet et aucune coordonnée montrés aux autres membres. Distance exacte optionnelle en mètres/km : interrupteur désactivé par défaut, position précise partagée seulement après activation et toucher du bouton, calcul serveur, affichage seulement si les deux membres ont consenti et partagé une position récente, expiration après 1 heure, retrait immédiat et avertissement de triangulation
- Le courriel d’un membre n’est jamais montré aux autres membres, même en privé ou après un match, et n’est retourné par aucune RPC membre/Admin
- Match seulement si les deux membres se sont aimés
- Photos publiques modérées (visage obligatoire, aucun nu), visibles seulement aux membres approuvés
- Photos et vidéos privées modérées, visibles seulement si le propriétaire active le déblocage après un match et/ou les demandes d’accès privé (les deux sont désactivés par défaut)
- Médias dans un bucket Supabase privé, avec URLs signées courtes
- Administration réservée aux rôles admin/modérateur : profils et médias en attente, membres, signalements et journal de modération
- Signalement confidentiel depuis Découverte, les matchs, les albums privés débloqués et le chat privé, avec un bouton dédié « 🚨 Signaler escorte / prostitution » qui présélectionne la raison `prostitution-escorte` et met immédiatement le profil d’un membre ordinaire en sourdine (statut suspendu) en attendant l’évaluation de l’équipe
- Chat texte privé seulement entre matchs réciproques actifs, avec badge de messages non lus, indicateur « Vu », blocage, signalement et retrait du match
- Aucune lecture des conversations privées dans l’interface d’administration
- Suppression de compte depuis Mon profil (double confirmation : taper SUPPRIMER puis confirmer) : le profil est masqué immédiatement (suspendu), l’administration termine la suppression des données applicatives depuis Admin > Demandes de suppression de compte, puis les fichiers Storage et l’utilisateur Auth sont supprimés manuellement dans le Supabase Dashboard; liens Confidentialité, Conditions d’utilisation et Suppression de compte en pied de page, et acceptation des conditions/confidentialité dans la case d’inscription

## Base de données

Exécuter les scripts dans l’ordre dans le SQL Editor du projet Supabase séparé :

1. `supabase/phase1.sql`
2. `supabase/phase2.sql`
3. `supabase/phase3.sql`
4. `supabase/phase4.sql`
5. `supabase/phase5.sql`
6. `supabase/limites-gratuit.sql` (ajustement des limites gratuites; idempotent, à exécuter après la phase 5 sur une installation existante)
7. `supabase/signalement-escorte.sql` (raison de signalement escorte/prostitution; idempotent, à exécuter après la phase 3 sur une installation existante)
8. `supabase/correction-approbation.sql` (correction de l’approbation des profils et du traitement des signalements escorte; idempotent, à exécuter sur une installation existante après `signalement-escorte.sql`)
9. `supabase/phase6-recherche.sql` (recherche par orientation/identité, âge et distance approximative; idempotent, à exécuter après les phases précédentes)
10. `supabase/correction-droits-internes.sql` (retire le droit d'exécution public par défaut des deux fonctions de trigger de protection et limite `current_member_role()` à `authenticated` pour les policies RLS; idempotent, à exécuter sur une installation existante après la phase 6)
11. `supabase/verification.sql` (vérification en lecture seule après la phase 6 et la correction des droits internes; une seule requête qui contrôle les objets installés sans modifier la base ni retourner de donnée de membre)
12. `supabase/suppression-compte.sql` (demandes de suppression de compte; idempotent, à exécuter après les phases précédentes; résultat attendu : « Envies secretes suppression compte prete »)
13. `supabase/correction-jaime.sql` (corrige l’ambiguïté PL/pgSQL `target_id` qui bloquait J’aime/Passer; idempotent, à exécuter après la phase 5 sur une installation existante; résultat attendu : « Envies secretes correction Jaime prete »)
14. `supabase/distance-exacte.sql` (distance exacte en mètres/km avec consentement des deux membres, position précise temporaire de 1 heure et calcul serveur; idempotent, à exécuter après les phases précédentes; résultat attendu : « Envies secretes distance exacte prete »)
15. `supabase/phase7-carte-proches.sql` (carte des proches en zones approximatives, opt-in réciproque; résultat attendu : « Envies secretes phase 7 carte proches prete »)
16. `supabase/phase8-stories-fil.sql` (stories 24 h et fil social modérés; résultat attendu : « Envies secretes phase 8 stories fil prete »)
17. `supabase/phase9-groupes.sql` (groupes thématiques modérés; résultat attendu : « Envies secretes phase 9 groupes prete »)
18. `supabase/phase10-appels-video.sql` (appels caméra Premium/VIP WebRTC entre matchs; résultat attendu : « Envies secretes phase 10 appels video prete »)
19. `supabase/phase11-international-pride.sql` (pays/ville/fuseau/devise d'affichage et badge Pride opt-in; résultat attendu : « Envies secretes phase 11 international pride prete »)
20. `supabase/position-profil.sql` (préférences DomVibe Top/Versatile/Bottom, Dom/Soumis/Switch et Safe/Bareback/Les deux; résultat attendu : « DomVibe preferences profil pretes »)
21. `supabase/phase12-differenciation-domvibe.sql` (compatibilité Dom/Soumis %, sécurité limites/mot de sécurité/check-in/consentement, soirées VIP modérées, défis/badges non explicites; résultat attendu : « DomVibe phase 12 differenciation prete »)
22. `supabase/correction-defis-badges.sql` (corrige l’ambiguïté PL/pgSQL `challenge_code` 42702 qui bloquait l’onglet Défis; idempotent, à exécuter après la phase 12 sur une installation existante; résultat attendu : « DomVibe correction defis prete »)
23. `supabase/recompense-defis-vip.sql` (tous les défis actifs complétés = 1 semaine VIP/Premium gratuite, une seule fois cycle 1, ajoutée après la fin Premium actuelle si déjà Premium; journal Admin; idempotent, à exécuter après la phase 12 et la correction Défis; résultat attendu : « DomVibe recompense defis VIP prete »)
24. `supabase/ccbill.sql` (préparation CCBill Premium 14,99 $ / 30 jours, **paiement désactivé** : sessions, abonnements, transactions, webhooks idempotents, annulation/remboursement/chargeback; aucun secret; résultat attendu : « DomVibe CCBill prepare paiement desactive »)
25. `supabase/verotel.sql` (préparation Verotel Premium 14,99 $ / 30 jours en plus de CCBill, **paiement désactivé** : modèle multi-fournisseurs, postbacks FlexPay idempotents, annulation/remboursement/chargeback; aucun secret; résultat attendu : « DomVibe Verotel prepare paiement desactive »)
26. `supabase/phase13-social-large.sql` (Découverte large sociale : identités Homme/Femme trans/Non-binaire choisies ou discrétion, mode discret/incognito, badge photo vérifiée par photo publique approuvée, Boost Premium, explorer une ville approximative, annuler un Passer, Super J’aime, visiteurs Premium; résultat attendu : « DomVibe phase 13 social large prete »)
27. `supabase/verification.sql` à nouveau, après les phases 7 à 13, les préférences DomVibe, la récompense Défis et les préparations CCBill et Verotel

La phase 2 ajoute la découverte, les J’aime, les matchs, les blocages et les médias. Les nouvelles photos et vidéos restent en attente jusqu’à leur approbation par l’administration ou la modération.

La phase 3 ajoute la section Administration (tableau de bord, profils en attente, membres et rôles, médias en attente, signalements confidentiels et journal de modération). Un membre ordinaire ne voit pas l’onglet Admin et les actions sont revérifiées côté serveur. Avant l’exécution de `phase3.sql`, l’onglet Admin affiche que l’administration n’est pas encore activée. Sur une installation existante, `signalement-escorte.sql` active côté serveur la raison dédiée `prostitution-escorte`; avant son exécution, le bouton dédié affiche un message clair et conserve le détail saisi. Aucune détection automatique n’est prétendue : c’est le signalement d’un membre qui met le profil ordinaire en sourdine, puis l’équipe confirme l’exclusion ou rejette le signalement et réactive le profil seulement si aucun autre signalement escorte ouvert ne le vise. Un admin/modérateur signalé n’est jamais mis en sourdine automatiquement, et une suspension manuelle n’est jamais levée par le rejet d’un signalement.

Sur une installation existante, exécuter aussi `correction-approbation.sql` : il corrige une ambiguïté SQL (`profile_id` / `status`) qui empêchait l’approbation des profils dans Admin et pouvait aussi bloquer le rejet d’un signalement escorte avec réactivation. Les erreurs des actions Admin affichent maintenant le code et le message Supabase nettoyés, sans secret, pour faciliter le diagnostic.

La phase 4 ajoute l’onglet Messages et le chat texte après un match. Une conversation existe seulement si les deux profils sont approuvés, si le match réciproque est actif et s’il n’y a aucun blocage. Les messages sont limités à 1000 caractères et à 20 envois par minute par membre. Bloquer ou retirer le match rend l’historique inaccessible aux deux membres sans le détruire physiquement. Avant l’exécution de `phase4.sql`, Messages affiche « Chat pas encore activé ». Le signalement depuis le chat ne copie pas automatiquement les messages dans le signalement.

Le rechargement du fil réessaie silencieusement une fois après un échec transitoire au retour dans l’onglet, efface l’erreur dès qu’un chargement réussit et affiche sinon le code/message Supabase nettoyés sans secret. Aucun script SQL supplémentaire n’est requis pour ce durcissement d’interface.

La phase 5 ajoute la section ⭐ Premium à 14,99 $/mois : J’aime illimités (gratuit : 20 par 24 heures), voir qui t’a aimé, filtres avancés par ville approximative et envie affichée, profil mis en avant à compatibilité égale, badge Premium, limites médias : gratuit 1 photo publique, 3 photos privées et 3 vidéos privées; Premium 12 photos publiques, 12 photos privées et 6 vidéos privées, toujours modérées et demandes d’accès privé affichées en priorité. Avant l’exécution de `phase5.sql`, la section affiche « Premium pas encore activé ». Verotel et CCBill sont préparés pour le site web (voir `docs/verotel-guide.md`, `docs/ccbill-guide.md`, `supabase/verotel.sql`, `supabase/ccbill.sql` et les Edge Functions `verotel-checkout` / `verotel-postback` / `ccbill-checkout` / `ccbill-webhook`), mais aucun paiement réel n’est branché pour le moment : les boutons « Paiement Verotel bientôt disponible » et « Paiement CCBill bientôt disponible » sont désactivés, aucune carte n’est collectée et aucun renouvellement automatique n’est actif. L’administrateur peut donner ou retirer Premium manuellement depuis Admin > Membres pour tester. Les comptes marchands Verotel Basic et CCBill, leurs frais, la devise CAD préparée, les taxes, le descripteur bancaire, les remboursements et les secrets serveur restent à confirmer avant l’ouverture des paiements. Android utilisera Google Play Billing et iOS les achats intégrés Apple si Premium y est vendu.

La phase 6 ajoute la recherche des membres dans Découverte, pour les membres gratuits comme Premium (les filtres Premium ville/envie restent séparés). Dans Mon profil, le membre choisit « Je suis » (Gay, Bi, Trans, Queer, Hétéro ou « Je préfère ne pas le dire »), s’il affiche son orientation sur sa carte, « Je recherche », sa tranche d’âge recherchée et la distance maximale qu’il veut parcourir depuis sa résidence (5 à 500 km ou illimitée). Par défaut, les profils existants n’affichent pas leur orientation; un filtre d’orientation restreint exclut les profils masqués pour ne rien révéler. La distance utilise, par priorité, la position de téléphone fortement arrondie si le membre l’a explicitement enregistrée, sinon le secteur postal de 3 caractères, sinon la ville approximative, avec de petites tables locales Québec/Canada dans le SQL; aucun appel externe de géocodage n’est fait et une ville/secteur inconnu donne une distance inconnue plutôt qu’inventée. Les préférences sensibles sont dans `member_search_profiles`, lisible seulement par le membre concerné; les RPC ne retournent jamais courriel, code postal ni coordonnées. Avant l’exécution de `phase6-recherche.sql`, Découverte continue de fonctionner et affiche que la nouvelle recherche doit être activée.

La distance exacte est désactivée par défaut. Dans Mon profil, le membre doit d'abord activer « Montrer ma distance exacte », accepter l'avertissement de triangulation, puis toucher séparément « Partager ma position précise pour 1 heure ». Les coordonnées précises sont dans `member_precise_locations`, sans accès direct du navigateur ni policy, et ne sont retournées par aucune RPC membre/Admin. Le serveur retourne seulement `exact_distance_m` dans Découverte, Qui m'a aimé, les matchs et les albums privés débloqués, seulement si les deux profils sont approuvés, sans blocage, avec interrupteur activé et position non expirée des deux côtés. Sinon, la distance approximative existante s'affiche. Désactiver, retirer, expirer ou perdre le statut approuvé rend la position inutilisable et l'efface; aucun historique n'est gardé. Avant l'exécution de `distance-exacte.sql`, l'interface affiche que la fonction doit être activée et la distance approximative continue de fonctionner.

Sur une installation existante, exécuter aussi `correction-droits-internes.sql` : les fonctions de trigger `protect_member_profile()` et `protect_member_media()` gardaient le droit d'exécution `PUBLIC` accordé par défaut par PostgreSQL, alors qu'elles ne sont pas des RPC du navigateur; le script le retire à `public`, `anon` et `authenticated` sans empêcher les triggers de fonctionner. Il limite aussi `current_member_role()` à `authenticated`, car les policies RLS l'appellent pour un membre connecté. Les scripts des phases 1 à 3 contiennent maintenant ces mêmes droits pour une réinstallation.

Les préférences DomVibe ajoutent, dans Mon profil, trois catégories indépendantes : position Top/Versatile/Bottom, rôle Dom/Soumis/Switch et pratique sexuelle Safe/Bareback/Les deux, avec les valeurs recherchées correspondantes. Chaque catégorie peut rester en mode **Discrétion / Ne pas afficher** : aucun badge n’apparaît, le profil peut être complété et un filtre précis exclut ce profil pour ne rien révéler. Si le membre active l’affichage d’une catégorie, un choix y est obligatoire; le badge apparaît alors dans Découverte, Qui m’a aimé, les matchs, les albums privés débloqués et Admin. Les filtres de Découverte respectent aussi les préférences recherchées du candidat; pour la pratique, « Les deux » est compatible avec Safe et Bareback. Aucun statut médical, diagnostic, traitement ou résultat de test n’est demandé. Avant l’exécution de `position-profil.sql`, l’interface avertit que ces choix/filtres doivent être activés et Découverte continue sans eux.

La phase 12 ajoute l’onglet **👑 DomVibe+**. La compatibilité en pourcentage utilise seulement les rôles/préférences affichés par les deux membres; un rôle en mode Discrétion donne aucun pourcentage. La carte de sécurité (limites strictes/souples, mot et signal de sécurité, aftercare) est privée par défaut et partagée seulement avec les matchs réciproques si le membre l’active; les confirmations de consentement et les check-ins sans GPS ni adresse exacte peuvent être partagés avec le match choisi. Les soirées chaudes sont organisées seulement par un membre VIP/Premium ayant une **photo publique approuvée (visage visible, aucune nudité)**, modérées avant publication, avec date, heures de début/fin, capacité et règles de consentement/limites. Ville et quartier sont publics; l’adresse exacte est visible seulement par l’organisateur, l’équipe de modération et les invités approuvés par l’organisateur. S’inscrire exige aussi une photo publique approuvée; l’organisateur approuve ou refuse chaque inscription, peut annuler sa soirée, et les membres peuvent signaler (escorte/prostitution masque immédiatement la soirée approuvée et enchaîne le signalement membre). Aucun prix ni paiement pour services sexuels. Les défis/badges sont non explicites (sécurité, consentement, communauté), masqués par défaut. Quand tous les défis actifs sont réellement complétés, le serveur accorde automatiquement **1 semaine VIP/Premium gratuite, une seule fois (cycle 1)**; si Premium est déjà actif, les 7 jours s’ajoutent après sa date de fin actuelle. La récompense est journalisée dans Admin et ne peut pas être forcée ni doublée depuis le navigateur. Avant l’exécution du script, DomVibe+ affiche « pas encore activé » et le reste fonctionne.

Après l’installation, `supabase/verification.sql` peut être collé dans une nouvelle requête du SQL Editor pour vérifier en lecture seule les tables, colonnes, fonctions, triggers, policies, droits, contraintes et le bucket privé `member-media`. Il produit une ligne par vérification (`✅ OK`, `⚠️ À VÉRIFIER` ou `❌ MANQUANT`) et se termine par le résumé « Envies secretes verification terminee ». Il vérifie les objets réellement installés dans la base; il ne peut pas relire le texte historique des requêtes enregistrées dans le dashboard Supabase.

## Suppression de compte

Le membre demande la suppression depuis **Mon profil > Supprimer mon compte** : il tape `SUPPRIMER`, confirme, et son profil est immédiatement masqué (statut suspendu, donc absent de Découverte, des matchs et du chat). Le dernier administrateur approuvé ne peut pas demander la suppression de son compte. Le membre peut annuler sa demande tant qu'elle n'est pas terminée, mais l'annulation ne réactive pas son profil : la réactivation se fait seulement par l'administration, après vérification, depuis Admin > Membres.

L'équipe voit les demandes dans **Admin > Demandes de suppression de compte** (pseudo, statut, dates et identifiant technique, jamais de courriel). Seul l'administrateur peut toucher **Terminer la suppression des données** (confirmation + taper `SUPPRIMER`) : cela supprime définitivement, côté base de données, le profil, les métadonnées des photos/vidéos, les messages, matchs, J'aime/Passer, blocages, demandes d'accès privé, préférences de recherche, la position précise temporaire, l'abonnement et les signalements impliquant ce membre. Le journal de modération est conservé mais anonymisé pour ce membre (pseudo cible et notes effacés). Les signalements ne peuvent pas être conservés anonymisés : leurs clés `reporter_id`/`reported_id` sont `NOT NULL` en cascade, donc ils sont supprimés avec le compte.

**Procédure finale obligatoire dans le Supabase Dashboard** (l'application ne contient aucune clé secrète et ne peut pas faire ces deux étapes) :

1. **Storage > `member-media`** : ouvrir le dossier portant l'identifiant technique du membre et supprimer tous ses fichiers. La liste exacte des chemins s'affiche dans Admin après le traitement et reste visible sur la demande terminée.
2. **Authentication > Users** : supprimer l'utilisateur Auth portant le même identifiant technique.

La suppression du compte n'est complète qu'après ces deux étapes. Tant que `supabase/suppression-compte.sql` n'a pas été exécuté dans le projet Supabase et testé de bout en bout avec un compte de test (demande, masquage, annulation, traitement Admin, puis étapes Storage et Authentication), la fonction publiée dans l'application affiche « pas encore activée » et la conformité complète du parcours de suppression ne doit pas être considérée comme établie.

Sur une installation existante, exécuter aussi `correction-jaime.sql` : dans `swipe_profile`, la colonne de sortie `target_id` de `RETURNS TABLE` rendait `ON CONFLICT (swiper_id, target_id)` ambigu en PL/pgSQL (erreur 42702), donc le premier J’aime/Passer échouait malgré des profils approuvés et Premium actif. La correction remplace l’upsert par un `UPDATE` qualifié suivi d’un `INSERT` si aucune ligne n’existe, sous les mêmes verrous consultatifs; les phases 2 et 5 contiennent maintenant la même correction pour une réinstallation. Les erreurs J’aime/Passer affichent maintenant le code et le message Supabase nettoyés, sans secret. L’onglet Matchs relit aussi « Qui m’a aimé » à chaque ouverture et au retour dans l’application, pour ne pas garder un état vide chargé avant l’arrivée d’un J’aime depuis un autre appareil.

## Préparation Google Play

Décisions du responsable : nom du développeur affiché **Envies secrètes** et courriel de soutien public **soutien@enviessecretes.app** (redirection gratuite du domaine; l'adresse de destination personnelle ne doit jamais être publiée). Les pages `confidentialite.html`, `conditions.html` et `suppression-compte.html` ainsi que `google-play/preparation.md` et `google-play/fiche.md` utilisent ces informations. Les pages légales restent des brouillons à faire relire : le nom légal du responsable, l'adresse si requise, les durées de conservation et le délai cible de suppression restent à confirmer.

## Multilingue

L'interface est disponible en français (défaut), anglais, espagnol, portugais, allemand et italien. Le sélecteur 🌐 est visible avant et après connexion, aussi sur les pages de confidentialité, conditions et suppression de compte. La langue du navigateur est détectée au premier passage, le choix est sauvegardé localement et peut être forcé avec `?lang=en` (ou `fr`, `es`, `pt`, `de`, `it`). Les dates suivent la langue choisie. Le dictionnaire local est dans `i18n.js`; aucun service de traduction externe n'est appelé. Les valeurs envoyées à Supabase restent inchangées : seule l'affichage est traduit. Les textes écrits par les membres (présentation, limites, messages) ne sont pas traduits automatiquement.


## Communauté (phases 7 à 11, publiées 2026-12-29, activation SQL par le responsable)

Onglet **🌈 Communauté** (`communaute.js`), avec repli clair « pas encore
activé » tant que le script SQL de chaque phase n'a pas été exécuté :

- **🗺️ Proches (phase 7)** : carte en zones/anneaux approximatifs, aucun
  point exact, aucune coordonnée envoyée au navigateur, aucune carte
  externe (donc aucune attribution/licence de tuiles et aucune position
  partagée avec un tiers). Opt-in réciproque désactivé par défaut, rayon
  5-500 km, secteur cardinal grossier, distance approximative ou exacte
  seulement selon les consentements existants, blocage/signalement
  (dont escorte/prostitution) sur chaque carte.
- **📸 Fil & stories (phase 8)** : publication texte et/ou photo publique
  **déjà approuvée** du membre (visage visible, aucun nu), story visible
  24 h après approbation, likes, commentaires modérés avant visibilité,
  anti-spam serveur, signalement de contenu (escorte = contenu masqué
  immédiatement + signalement membre enchaîné, sourdine immédiate),
  files Admin stories/fil/commentaires et signalements, journalisés.
- **👥 Groupes (phase 9)** : groupes thématiques proposés par les membres,
  approuvés par l'équipe avant d'apparaître; adhésion, rôles
  propriétaire/modérateur/membre, messages modérés avant visibilité
  (propriétaire/modérateur du groupe ou équipe), signalement/blocage,
  files Admin groupes et signalements. Séparés du chat privé 1-à-1, qui
  reste entre matchs sans lecture de routine par l'équipe.
- **📹 Appels VIP (phase 10)** : WebRTC 1-à-1 entre matchs réciproques
  seulement si les deux sont Premium/VIP, sonnerie avec acceptation
  explicite, micro/caméra, raccrocher, blocage/signalement, aucun
  enregistrement. Signalisation éphémère par RPC + polling, supprimée
  après l'appel. STUN public seulement, **aucun TURN configuré** :
  certains réseaux (NAT strict) empêcheront la connexion — limite
  affichée dans l'interface.
- **🌍 International / Pride (phase 11)** : interface en 12 langues
  (fr/en/es/pt/de/it complètes; nl/zh/ja/ko/ar/hi ajoutées — Communauté
  traduite au complet, écrans principaux traduits, repli français
  ailleurs; arabe en RTL), pays/ville d'affichage, fuseau horaire avec
  horloge, devise d'affichage Premium (CAD/USD/EUR/GBP/AUD/JPY/CHF/MXN/
  BRL/INR/KRW, conversion indicative datée, prix de référence
  14,99 $ CAD, aucun paiement branché), badge Pride arc-en-ciel opt-in
  (rainbow/bi/trans/queer) qui ne révèle jamais une orientation masquée,
  barre Pride dans l'interface. Aucune conformité mondiale n'est
  prétendue : les règles par pays restent à valider avant ouverture.
- **🔴 Live** : préparé mais **désactivé honnêtement**, aucun faux live.
  Plan technique/coûts/modération dans `docs/live-video-plan.md`
  (SFU type LiveKit/Cloudflare Calls, TURN, modération en direct, 18+,
  nudité, prostitution, chargebacks).
- **👑 DomVibe** : marque en préparation dans `brand/` (logo SVG original
  couronne/flamme, palette, maquettes `brand/apercu.html`, textes FR/EN,
  plan domaine/migration/Play). Aperçu réversible `?brand=domvibe`
  seulement; **aucun renommage définitif, aucun domaine acheté**,
  Envies secrètes et enviessecretes.app restent actuels.

## Google / SEO

- Page publique de présentation : `domvibe.html`.
- `robots.txt` autorise les pages publiques et bloque les dossiers techniques.
- `sitemap.xml` liste seulement l’accueil, la présentation, la confidentialité,
  les conditions et la suppression de compte.
- Les écrans privés des membres restent derrière la connexion et sont marqués
  `data-nosnippet` dans l’application monopage.
- Guide Search Console et vérification DNS Porkbun :
  `docs/google-search-console-guide.md`. L’indexation et le classement restent
  décidés par Google; aucun classement n’est garanti.


## DomVibe social large (phase 13)

L’interface garde les deux mecs DomVibe comme image principale, les couleurs noir/rouge/or et un format large avec moins de défilement : stories approuvées en haut de Découverte, filtres rapides Maître/Soumis/Switch et Hommes sexy/Femmes trans/Non-binaires/Queer, grande carte profil large, filtres détaillés repliables. Aucun personnage exemple nommé n’est utilisé. Les identités Homme, Femme trans et Non-binaire s’ajoutent aux choix existants; l’affichage reste optionnel et un filtre précis exclut les profils qui masquent leur identité. Le badge « Photo vérifiée » signifie seulement qu’une photo publique avec visage clair et sans nudité a été approuvée par la modération humaine, pas une vérification biométrique d’identité. Le mode discret retire le membre de Découverte et empêche l’enregistrement de visites, sans couper les matchs/conversations existants. Explorer une ville utilise une ville approximative seulement. Annuler un Passer vise le dernier Passer récent. Le Boost Premium met le profil en avant temporairement. Les visiteurs sont visibles seulement avec Premium; sans Premium, seul un nombre est montré. Aucun courriel membre n’est retourné. Avant l’exécution de `phase13-social-large.sql`, l’interface garde les fonctions existantes et affiche que les nouvelles fonctions doivent être activées.
