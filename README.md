# Envies secrètes

Tes fantasmes, entre mecs consentants.

Application mobile française de rencontres entre hommes adultes (18 ans et plus), avec profils modérés avant publication, envies, limites, discrétion et visibilité seulement après un match si le membre le choisit.

- Aucune adresse exacte
- Aucune photo explicite publique
- Consentement et respect des limites obligatoires
- Comptes et profils dans un projet Supabase séparé
- Découverte réservée aux profils approuvés
- Match seulement si les deux membres se sont aimés
- Photos publiques modérées, visibles seulement aux membres approuvés
- Photos et vidéos privées modérées, visibles seulement si le propriétaire active le déblocage après un match et/ou les demandes d’accès privé (les deux sont désactivés par défaut)
- Médias dans un bucket Supabase privé, avec URLs signées courtes
- Administration réservée aux rôles admin/modérateur : profils et médias en attente, membres, signalements et journal de modération
- Signalement confidentiel depuis Découverte, les matchs et les albums privés débloqués
- Chat texte privé seulement entre matchs réciproques actifs, avec badge de messages non lus, indicateur « Vu », blocage, signalement et retrait du match
- Aucune lecture des conversations privées dans l’interface d’administration

## Base de données

Exécuter les scripts dans l’ordre dans le SQL Editor du projet Supabase séparé :

1. `supabase/phase1.sql`
2. `supabase/phase2.sql`
3. `supabase/phase3.sql`
4. `supabase/phase4.sql`

La phase 2 ajoute la découverte, les J’aime, les matchs, les blocages et les médias. Les nouvelles photos et vidéos restent en attente jusqu’à leur approbation par l’administration ou la modération.

La phase 3 ajoute la section Administration (tableau de bord, profils en attente, membres et rôles, médias en attente, signalements confidentiels et journal de modération). Un membre ordinaire ne voit pas l’onglet Admin et les actions sont revérifiées côté serveur. Avant l’exécution de `phase3.sql`, l’onglet Admin affiche que l’administration n’est pas encore activée.

La phase 4 ajoute l’onglet Messages et le chat texte après un match. Une conversation existe seulement si les deux profils sont approuvés, si le match réciproque est actif et s’il n’y a aucun blocage. Les messages sont limités à 1000 caractères et à 20 envois par minute par membre. Bloquer ou retirer le match rend l’historique inaccessible aux deux membres sans le détruire physiquement. Avant l’exécution de `phase4.sql`, Messages affiche « Chat pas encore activé ». Le signalement depuis le chat ne copie pas automatiquement les messages dans le signalement.
