# Envies secrètes

Tes fantasmes, entre mecs consentants.

Application mobile française de rencontres entre hommes adultes (18 ans et plus), avec profils modérés avant publication, envies, limites, discrétion et visibilité seulement après un match si le membre le choisit.

- Aucune adresse exacte
- Aucune prostitution ne sera acceptée : tout compte qui offre ou demande des services sexuels payants ou d’escorte sera exclu automatiquement. La règle est affichée clairement sur la première page, avant connexion ou inscription, puis reprise à l’inscription, dans le profil et dans les rappels de modération Admin. L’application ne détecte pas automatiquement ces offres : l’exclusion se fait par modération, signalement, refus du profil ou suspension du membre
- Photo publique : visage du membre clairement visible obligatoire et aucune nudité, vérifiés par la modération humaine avant approbation (aucune détection automatique)
- Consentement et respect des limites obligatoires
- Comptes et profils dans un projet Supabase séparé
- Découverte réservée aux profils approuvés
- Match seulement si les deux membres se sont aimés
- Photos publiques modérées (visage obligatoire, aucun nu), visibles seulement aux membres approuvés
- Photos et vidéos privées modérées, visibles seulement si le propriétaire active le déblocage après un match et/ou les demandes d’accès privé (les deux sont désactivés par défaut)
- Médias dans un bucket Supabase privé, avec URLs signées courtes
- Administration réservée aux rôles admin/modérateur : profils et médias en attente, membres, signalements et journal de modération
- Signalement confidentiel depuis Découverte, les matchs, les albums privés débloqués et le chat privé, avec un bouton dédié « 🚨 Signaler escorte / prostitution » qui présélectionne la raison `prostitution-escorte` et met immédiatement le profil d’un membre ordinaire en sourdine (statut suspendu) en attendant l’évaluation de l’équipe
- Chat texte privé seulement entre matchs réciproques actifs, avec badge de messages non lus, indicateur « Vu », blocage, signalement et retrait du match
- Aucune lecture des conversations privées dans l’interface d’administration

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

La phase 2 ajoute la découverte, les J’aime, les matchs, les blocages et les médias. Les nouvelles photos et vidéos restent en attente jusqu’à leur approbation par l’administration ou la modération.

La phase 3 ajoute la section Administration (tableau de bord, profils en attente, membres et rôles, médias en attente, signalements confidentiels et journal de modération). Un membre ordinaire ne voit pas l’onglet Admin et les actions sont revérifiées côté serveur. Avant l’exécution de `phase3.sql`, l’onglet Admin affiche que l’administration n’est pas encore activée. Sur une installation existante, `signalement-escorte.sql` active côté serveur la raison dédiée `prostitution-escorte`; avant son exécution, le bouton dédié affiche un message clair et conserve le détail saisi. Aucune détection automatique n’est prétendue : c’est le signalement d’un membre qui met le profil ordinaire en sourdine, puis l’équipe confirme l’exclusion ou rejette le signalement et réactive le profil seulement si aucun autre signalement escorte ouvert ne le vise. Un admin/modérateur signalé n’est jamais mis en sourdine automatiquement, et une suspension manuelle n’est jamais levée par le rejet d’un signalement.

Sur une installation existante, exécuter aussi `correction-approbation.sql` : il corrige une ambiguïté SQL (`profile_id` / `status`) qui empêchait l’approbation des profils dans Admin et pouvait aussi bloquer le rejet d’un signalement escorte avec réactivation. Les erreurs des actions Admin affichent maintenant le code et le message Supabase nettoyés, sans secret, pour faciliter le diagnostic.

La phase 4 ajoute l’onglet Messages et le chat texte après un match. Une conversation existe seulement si les deux profils sont approuvés, si le match réciproque est actif et s’il n’y a aucun blocage. Les messages sont limités à 1000 caractères et à 20 envois par minute par membre. Bloquer ou retirer le match rend l’historique inaccessible aux deux membres sans le détruire physiquement. Avant l’exécution de `phase4.sql`, Messages affiche « Chat pas encore activé ». Le signalement depuis le chat ne copie pas automatiquement les messages dans le signalement.

La phase 5 ajoute la section ⭐ Premium à 14,99 $/mois : J’aime illimités (gratuit : 20 par 24 heures), voir qui t’a aimé, filtres avancés par ville approximative et envie affichée, profil mis en avant à compatibilité égale, badge Premium, limites médias : gratuit 1 photo publique, 3 photos privées et 3 vidéos privées; Premium 12 photos publiques, 12 photos privées et 6 vidéos privées, toujours modérées et demandes d’accès privé affichées en priorité. Avant l’exécution de `phase5.sql`, la section affiche « Premium pas encore activé ». Aucun paiement réel n’est branché pour le moment : le bouton indique « Paiement bientôt disponible », aucune carte n’est collectée et aucun renouvellement automatique n’est actif. L’administrateur peut donner ou retirer Premium manuellement depuis Admin > Membres pour tester. Le fournisseur de paiement adapté aux rencontres adultes au Canada, la devise, les taxes et les conditions restent à confirmer avant l’ouverture des paiements.
