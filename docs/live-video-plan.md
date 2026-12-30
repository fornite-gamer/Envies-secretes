# Live vidéo — plan technique (préparé, désactivé)

État actuel : **aucun live n'est actif**. L'onglet Live de la Communauté
affiche honnêtement « préparé mais désactivé ». Il n'y a aucun faux live.
Les appels caméra 1-à-1 Premium/VIP (phase 10) sont une fonction séparée.

## Pourquoi pas tout de suite
Un live public sûr demande plus qu'un bouton :
- un serveur vidéo SFU (Selective Forwarding Unit) qui relaie les flux
  vers plusieurs spectateurs : par exemple LiveKit Cloud, Cloudflare
  Calls, Daily ou Twilio Video — tous facturent à la minute-participant
  et/ou au Go transféré, avec des prix à revérifier au moment de choisir;
- un serveur TURN pour les réseaux qui bloquent le pair-à-pair;
- de la modération en direct : qui regarde, qui peut couper un live en
  quelques secondes, journal des interventions, signalement en direct;
- des règles appliquées : 18+, aucune nudité publique (règle actuelle des
  photos publiques), aucune prostitution/escorte, consentement de toutes
  les personnes filmées, aucun mineur;
- une politique d'enregistrement claire (par défaut : aucun enregistrement,
  sauf preuve de modération encadrée légalement);
- la gestion des abus : blocage, exclusion immédiate, anti-spam du chat
  live, limites de spectateurs, délai de diffusion si nécessaire;
- les coûts et les risques de paiement (chargebacks) si le live devient
  payant, plus les règles Google Play sur le contenu généré par les
  utilisateurs et le contenu adulte.

## Étapes proposées avant activation
1. Décision du responsable : live public modéré, live Premium seulement, ou
   pas de live. Budget mensuel maximal accepté.
2. Choisir le fournisseur SFU + TURN, vérifier ses règles sur le contenu
   adulte (plusieurs fournisseurs l'interdisent), ses prix exacts et la
   région d'hébergement des données.
3. Prototype fermé : un seul diffuseur (équipe), spectateurs membres
   approuvés, bouton « couper » admin, signalement, aucun chat au début.
4. Modération : file d'attente des demandes de live approuvées à l'avance,
   horaire, règles affichées, intervention en direct testée.
5. Pages légales et fiche Google Play mises à jour (données, contenu
   utilisateur, modération), puis ouverture graduelle.

## Coûts à prévoir (ordres de grandeur, à revérifier)
- SFU : facturation par minute de participant et bande passante; un live
  d'une heure avec beaucoup de spectateurs peut coûter plus cher que tout
  l'hébergement actuel de l'application.
- TURN : bande passante relayée facturée au Go.
- Modération humaine pendant les lives : le vrai coût principal.
Aucun montant exact n'est promis ici : les prix des fournisseurs changent
et doivent être montrés au responsable avant tout achat ou abonnement.
