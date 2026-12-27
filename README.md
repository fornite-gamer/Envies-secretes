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

## Base de données

Exécuter les scripts dans l’ordre dans le SQL Editor du projet Supabase séparé :

1. `supabase/phase1.sql`
2. `supabase/phase2.sql`

La phase 2 ajoute la découverte, les J’aime, les matchs, les blocages et les médias. Les nouvelles photos et vidéos restent en attente jusqu’à leur approbation par l’administration ou la modération.
