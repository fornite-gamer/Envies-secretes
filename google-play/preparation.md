# Envies secrètes — Préparation Google Play

> Document de préparation seulement. **Aucun compte développeur n'a été créé,
> rien n'a été soumis à Google.** Dernière mise à jour : 27 décembre 2026.
> Les règles de Google Play changent : revérifier chaque point dans la
> Google Play Console au moment de le faire.

Contexte : Envies secrètes est aujourd'hui une PWA installable à
https://enviessecretes.app/ (rencontres entre hommes adultes 18+ consentants,
profils/photos/vidéos modérés avant visibilité, chat privé 1-à-1 après match,
aucune prostitution/escorte, courriels jamais montrés aux membres, aucune
adresse exacte). Pour Google Play, il faudra emballer la PWA en application
Android (fichier `.aab`), par exemple en *Trusted Web Activity* (TWA) avec
Bubblewrap ou PWABuilder, puis passer l'examen de Google.

---

## 1. Vue d'ensemble et délais réalistes

**Compter environ 3 à 5 semaines** entre la création du compte développeur et
une publication possible, si tout va bien :

| Étape | Durée typique |
|---|---|
| Créer le compte développeur + vérification d'identité | Quelques jours (parfois plus) |
| Préparer la fiche, les pages légales, le compte test | Quelques jours (en parallèle) |
| Emballer la PWA en `.aab` (TWA) et tester | 1 à 3 jours |
| **Test fermé obligatoire : 12 testeurs, 14 jours continus** | **14 jours minimum, non négociable** |
| Demande d'accès à la production + réponses Google | Quelques jours |
| Examen de l'application par Google (app de rencontres = examen plus strict) | Quelques jours à plus d'une semaine; prévoir un refus et une correction possibles |

Le test fermé de 14 jours est le plus gros bloc : il faut donc recruter les
12 testeurs **avant** de commencer, pas pendant.

---

## 2. Compte développeur Google Play

- [ ] Créer un compte Google dédié ou utiliser un compte existant (décision du responsable).
- [ ] Payer les **25 $ US, une seule fois**, pour le compte développeur Google Play.
- [ ] Choisir le type de compte : **personnel** ou **organisation**.
  - Personnel : vérification d'identité avec pièce d'identité officielle,
    adresse et numéro de téléphone. Le test fermé 12 testeurs / 14 jours
    s'applique (voir section 7).
  - Organisation : il faut une entreprise enregistrée et un numéro D-U-N-S;
    le test fermé obligatoire ne s'applique pas de la même façon, mais les
    démarches sont plus lourdes. **Décision à prendre par le responsable.**
- [ ] Compléter la vérification d'identité demandée par Google
  (pièce d'identité, adresse, téléphone). Ces informations sont pour Google;
  certaines (nom du développeur, courriel de soutien) deviennent publiques.
- [x] Nom du développeur affiché sur Google Play, choisi par le responsable :
  **Envies secrètes**. Il sera **public** sur la fiche de l'application.
- [x] Courriel de soutien public créé par redirection gratuite du domaine :
  **soutien@enviessecretes.app**. Il sera affiché sur la fiche et dans les
  pages légales. L'adresse de destination personnelle ne doit jamais être publiée.
- [ ] Accepter les conditions du programme développeur Google Play.

## 3. Pages légales à publier avant la soumission

Google exige des URL publiques et fonctionnelles. Les brouillons sont prêts
dans le dossier `site/`; ils doivent être complétés (responsable légal et autres champs restants),
relus, puis publiés. Le courriel de soutien public y est maintenant indiqué :

- [ ] Politique de confidentialité : `https://enviessecretes.app/confidentialite.html`
- [ ] Conditions d'utilisation : `https://enviessecretes.app/conditions.html`
      (pas toujours exigées par Google, mais importantes pour une app de rencontres)
- [ ] Page de suppression de compte : `https://enviessecretes.app/suppression-compte.html`
      **obligatoire** pour toute app avec création de compte : Google demande
      une URL web où l'utilisateur peut demander la suppression de son compte
      et de ses données, en plus de la suppression dans l'application
      (Mon profil > Supprimer mon compte).
- [ ] Vérifier que la suppression de compte fonctionne vraiment de bout en bout
      (compte Auth, profil, médias, messages, matchs, préférences) avant de la déclarer.
- [ ] Retirer la mention « brouillon » des pages seulement après relecture
      et remplissage des champs `[À COMPLÉTER PAR LE RESPONSABLE : …]`.

## 4. Emballage Android (PWA → application)

- [ ] Générer le paquet Android `.aab` en Trusted Web Activity (Bubblewrap ou
      PWABuilder) à partir de https://enviessecretes.app/ .
- [ ] Publier le fichier de liaison `/.well-known/assetlinks.json` sur le domaine
      pour prouver que l'app et le site appartiennent au même propriétaire
      (sinon l'app affiche une barre d'adresse et peut être refusée).
- [ ] Choisir le nom du paquet (package name), ex. `app.enviessecretes.twa` —
      **définitif**, impossible à changer après publication.
      **[À COMPLÉTER PAR LE RESPONSABLE : confirmer le nom du paquet]**
- [ ] Activer **Play App Signing** (Google garde la clé de signature) et
      sauvegarder les clés/mots de passe en lieu sûr.
- [ ] Tester l'app installée : connexion, inscription, profil, découverte,
      match, chat, signalement, blocage, suppression de compte.

## 5. Fiche Google Play (store listing)

- [ ] Nom de l'application : « Envies secrètes » (max 30 caractères).
- [ ] Description courte (max 80 caractères) et description longue
      (max 4000 caractères), en français d'abord. Rester honnête : rencontres
      entre hommes adultes consentants, modération, 18+. Ne pas promettre de
      contenu sexuel explicite (risque de refus, voir section 10).
- [ ] Icône 512 × 512 px (on a déjà l'icône flamme rouge; vérifier le rendu).
- [ ] Image de présentation (feature graphic) 1024 × 500 px.
- [ ] Captures d'écran téléphone : au moins 2, idéalement 4 à 8.
      Utiliser des profils de test fictifs, **aucune vraie photo de membre,
      aucune nudité, aucun contenu explicite** dans les captures.
- [ ] Catégorie : **Rencontres (Dating)**.
- [ ] Coordonnées publiques : courriel de soutien **soutien@enviessecretes.app**, site web
      https://enviessecretes.app/ .
- [ ] **Pays/régions de diffusion** : commencer petit (ex. Canada seulement,
      ou Québec + reste du Canada) pour limiter la modération au lancement,
      élargir plus tard.
      **[À COMPLÉTER PAR LE RESPONSABLE : pays/régions de diffusion]**

## 6. Déclarations obligatoires dans la Play Console

- [ ] **Classification du contenu (questionnaire IARC)** : répondre honnêtement —
      app de rencontres, contenu généré par les utilisateurs, références à la
      sexualité, photos privées possibles entre adultes consentants.
      Résultat attendu : **18+** (Mature / Adults only selon la région).
      Ne jamais viser une classification plus basse que la réalité.
- [ ] **Public cible** : 18 ans et plus seulement. Déclarer que l'app ne vise
      pas les enfants.
- [ ] **Sécurité des données (Data safety)** : déclarer chaque type de donnée
      recueillie, si elle est partagée, et si elle est chiffrée en transit.
      Pour Envies secrètes, prévoir notamment :
  - [ ] Informations personnelles : adresse courriel, pseudo/identifiant,
        autres informations de profil (âge, présentation, envies/limites,
        orientation optionnelle; préférences DomVibe optionnelles
        Top/Versatile/Bottom, Dom/Soumis/Switch et Safe/Bareback/Les deux,
        avec mode Discrétion par catégorie et aucun statut médical demandé).
  - [ ] Photos et vidéos (publiques modérées; privées modérées).
  - [ ] Messages (chat privé 1-à-1).
  - [ ] Localisation **approximative** (ville, secteur postal 3 caractères,
        position fortement arrondie optionnelle) et localisation **précise
        optionnelle** seulement après activation de l'interrupteur et partage
        explicite pour 1 heure; coordonnées jamais montrées aux membres,
        distance exacte seulement si les deux membres ont consenti.
  - [ ] Activité dans l'app : likes, matchs, blocages, signalements.
  - [ ] Aucune donnée financière (aucun paiement branché pour l'instant).
  - [ ] Chiffrement en transit : oui (HTTPS). Suppression de compte offerte :
        oui, avec l'URL de la section 3.
  - [ ] Cohérence totale avec `confidentialite.html` : Google compare les deux.
- [ ] **Accès à l'application (App access)** : fournir un **compte test pour
      les réviseurs Google** (courriel + mot de passe) avec un profil déjà
      approuvé, plus des instructions claires en français/anglais simple.
      Sans compte test fonctionnel, refus presque certain pour une app
      derrière connexion. Prévoir aussi un deuxième profil de test approuvé
      pour que le réviseur voie la découverte, un match et le chat.
      **[À COMPLÉTER PAR LE RESPONSABLE : compte(s) test réviseurs]**
- [ ] **Publicités** : déclarer « aucune publicité » (aucun analytics/pub connus).
- [ ] **Contenu généré par les utilisateurs** : déclarer les mécanismes en place —
      modération avant publication, signalement, blocage, conditions
      d'utilisation acceptées à l'inscription. Google l'exige pour les apps
      sociales/de rencontres.
- [ ] **Applications de rencontres** : répondre aux questions spécifiques
      éventuelles de la console (vérification d'âge, modération, sécurité).
- [ ] **Fonctionnalités financières** : déclarer honnêtement selon la décision
      Premium (section 9).

## 7. Test fermé obligatoire (compte personnel récent)

Pour un **compte développeur personnel créé après le 13 novembre 2023**,
Google exige, avant la production :

- [ ] Lancer un **test fermé** (closed testing) avec **au moins 12 testeurs**
      qui acceptent l'invitation (opt-in) avec leur compte Google.
- [ ] Les 12 testeurs doivent rester inscrits **14 jours continus** avec l'app
      installée. Si un testeur se retire, le compteur peut repartir ou bloquer.
- [ ] Recruter **plus que 12** personnes (viser 15-20) pour absorber les abandons.
      **[À COMPLÉTER PAR LE RESPONSABLE : liste des 12+ testeurs et leurs courriels Google]**
- [ ] Donner aux testeurs des consignes simples : installer, créer un compte,
      compléter un profil, tester découverte/match/chat, signaler les bogues.
      Prévoir la modération de leurs profils comme de vrais membres.
- [ ] Après les 14 jours, remplir la **demande d'accès à la production** :
      Google pose des questions sur le test (qui a testé, ce qui a été appris,
      changements faits). Répondre sérieusement et concrètement.
- [ ] Attendre la réponse de Google avant de pouvoir publier en production.

## 8. Examen et publication

- [ ] Soumettre la version de production (`.aab`) + fiche complète.
- [ ] Examen Google : les apps de rencontres sont examinées de près
      (modération, âge, contenu, suppression de compte, compte test).
- [ ] En cas de refus : lire le motif exact, corriger, resoumettre.
      Ne jamais resoumettre sans changement.
- [ ] Après approbation : publication progressive possible (déploiement par
      pourcentage) et surveillance des avis, des signalements et des plantages.
- [ ] Garder le site/PWA en ligne : l'app TWA dépend du site
      https://enviessecretes.app/ pour fonctionner.

## 9. Décision Premium à prendre avant la soumission

Aujourd'hui : Premium affiché à 14,99 $/mois, **paiement non branché, aucun
achat possible dans l'app**, octroi manuel par l'Admin seulement.

Deux options pour Google Play :

1. **Lancer sans achat** (recommandé pour la première soumission) :
   déclarer aucun achat intégré; s'assurer que l'app n'incite pas à payer
   hors de Google Play (pas de lien « paie ici » vers un site externe pour un
   service numérique, ce qui enfreint les règles). Ajuster l'écran Premium
   pour ne pas promettre un achat impossible.
2. **Brancher Google Play Billing** : obligatoire si on vend des services
   numériques (Premium) dans l'app Android. Implique : compte marchand
   Google Payments, produits/abonnements dans la console, intégration
   technique, commission Google sur les ventes, gestion des annulations et
   remboursements, taxes. Plus de travail et un examen financier de plus.

**[À COMPLÉTER PAR LE RESPONSABLE : décision Premium — lancement sans achat ou Play Billing]**

## 10. Risques de refus et comment les réduire

Une app de rencontres avec contenu sexuel entre adultes est dans la zone la
plus surveillée de Google Play. Principaux risques et atténuations déjà en place
ou à renforcer :

| Risque | Atténuation |
|---|---|
| Contenu sexuel explicite / pornographie | Photos publiques : visage obligatoire, aucun nu, modérées avant visibilité. Médias privés modérés, jamais en découverte, débloqués seulement après match ou demande acceptée. Ne rien montrer d'explicite dans la fiche ni les captures. |
| Mineurs | 18+ déclaré partout, âge au profil, classification 18+, public cible adultes, fermeture des comptes mineurs, signalement. |
| Prostitution / escorte | Interdiction claire dès la première page et dans les conditions, bouton « Signaler escorte / prostitution », masquage immédiat du profil signalé, exclusion après confirmation. |
| Contenu généré par les utilisateurs non modéré | Modération **avant** publication des profils, photos et vidéos; signalement et blocage dans l'app; journal de modération. Le décrire clairement dans les déclarations. |
| Harcèlement / non-consentement | Chat privé 1-à-1 après match seulement, blocage, signalement, règles écrites dans les conditions. |
| Suppression de compte absente ou incomplète | Suppression dans l'app (Mon profil > Supprimer mon compte) + page web publique `suppression-compte.html` + déclaration Data safety cohérente. Tester de bout en bout. |
| Réviseur incapable d'entrer dans l'app | Compte test approuvé + deuxième profil + instructions (section 6). |
| Données sensibles mal déclarées | Data safety alignée sur `confidentialite.html` : localisation approximative et précise optionnelle déclarées honnêtement, courriel jamais partagé aux membres, hébergement Supabase (Ohio) déclaré dans la politique. |
| Paiement hors Google Play | Lancer sans achat ou utiliser Play Billing; aucun lien de paiement externe dans l'app (section 9). |
| Fiche trompeuse ou trop suggestive | Description honnête, captures propres avec profils fictifs, pas de promesses sexuelles. |

Reste un risque réel de refus même en faisant tout bien : prévoir du temps
pour corriger et resoumettre, et garder la PWA comme canal principal en
attendant.

## 11. Qui fait quoi

### Le responsable (seul lui peut le faire)
- [ ] Créer le compte développeur et payer les 25 $ US.
- [ ] Vérification d'identité Google (pièce d'identité, adresse, téléphone).
- [ ] Choisir : type de compte (personnel/organisation), pays de diffusion,
      décision Premium. Nom du développeur affiché et courriel de soutien
      public sont déjà choisis (voir section 2).
- [ ] Recruter les 12+ testeurs et leur faire accepter l'invitation.
- [ ] Approuver les profils de test et des testeurs dans l'Admin.
- [ ] Relire et valider les pages légales (idéalement avec un avis juridique).
- [ ] Répondre aux demandes de Google qui exigent le propriétaire du compte.

### Muse (peut préparer)
- [ ] Pages légales (fait en brouillon : confidentialité, conditions, suppression).
- [ ] Textes de la fiche (descriptions courte/longue), réponses types aux
      questionnaires (classification, Data safety, accès app) à valider.
- [ ] Emballage TWA (`.aab`, `assetlinks.json`), icônes et captures à partir
      de profils fictifs.
- [ ] Instructions pour les testeurs et pour les réviseurs Google.
- [ ] Corrections après un éventuel refus, selon le motif reçu.

## 12. Informations manquantes (à fournir avant de commencer)

- [ ] Nom légal du responsable pour les pages légales
- [ ] Type de compte : personnel ou organisation
- [ ] Pays/régions de diffusion au lancement
- [ ] Compte(s) test pour les réviseurs Google
- [ ] Liste de 12+ testeurs (courriels Google) pour le test fermé
- [ ] Décision Premium : lancement sans achat ou Google Play Billing
- [ ] Confirmation du nom du paquet Android (définitif)
- [ ] Durées de conservation à confirmer (signalements/journal, sauvegardes)
      et délai cible de suppression, pour finaliser les pages légales

## 13. Checklist finale avant soumission

- [ ] Compte développeur créé, identité vérifiée, 25 $ US payés
- [ ] Pages légales complétées, relues et en ligne (confidentialité, conditions, suppression)
- [ ] Suppression de compte testée de bout en bout (app + courriel)
- [ ] `.aab` TWA généré, `assetlinks.json` en ligne, app testée sur un vrai téléphone
- [ ] Fiche complète : nom, descriptions, icône 512, image 1024 × 500, captures propres
- [ ] Classification 18+ obtenue via le questionnaire
- [ ] Data safety remplie et cohérente avec la politique de confidentialité
- [ ] Compte test réviseurs fonctionnel + instructions
- [ ] Déclarations : aucune pub, contenu utilisateur modéré, public cible 18+
- [ ] Test fermé : 12+ testeurs actifs pendant 14 jours continus
- [ ] Demande d'accès à la production approuvée par Google
- [ ] Décision Premium appliquée (sans achat ou Play Billing)
- [ ] Soumission production, puis suivi de l'examen et des éventuelles corrections

## Communauté phases 7 à 11 (2026-12-29)
- [ ] Exécuter dans Supabase, dans l'ordre : distance-exacte.sql (si pas
  fait), phase7-carte-proches.sql, phase8-stories-fil.sql,
  phase9-groupes.sql, phase10-appels-video.sql,
  phase11-international-pride.sql, position-profil.sql,
  phase12-differenciation-domvibe.sql, puis verification.sql.
- [ ] Tester avec Gayboy (admin) et Gayboyx : carte réciproque, story/fil
  approuvés, groupe approuvé + message approuvé, appel caméra entre les
  deux comptes Premium, préférences/badge Pride, badges et filtres
  Top/Versatile/Bottom, Dom/Soumis/Switch et Safe/Bareback/Les deux,
  y compris le mode Discrétion qui cache le badge et exclut des filtres précis.
- [ ] Décider DomVibe (domaine, marques) avant tout renommage; aperçu
  réversible seulement pour le moment.
- [ ] Live vidéo : décision + budget + fournisseur SFU/TURN avant tout
  développement; rien n'est actif.

## DomVibe+ phase 12 (2026-12-29)
- [ ] Tester compatibilité (rôle affiché vs Discrétion), carte de
  sécurité partagée seulement aux matchs, confirmations de consentement,
  check-in partagé/non partagé et en retard.
- [ ] Tester soirée VIP : organisateur VIP/Premium + photo publique
  approuvée obligatoires; inscription avec photo approuvée obligatoire;
  modération avant publication; ville/quartier publics; adresse exacte
  invisible avant approbation de l’invité, visible après; capacité;
  refus/annulation/signalement escorte.
- [ ] Déclarer dans Sécurité des données : préférences/compatibilité,
  limites et mot de sécurité partagés selon choix, check-ins sans GPS,
  événements et adresse exacte d’événement réservée aux invités approuvés,
  badges masqués par défaut; tous les défis terminés = 1 semaine VIP/Premium gratuite unique. Aucune prostitution ni paiement pour
  services sexuels.


> Verotel et CCBill sont préparés seulement pour le site web et restent désactivés. Ils ne doivent pas être utilisés comme paiement externe dans l'application Android; Premium vendu dans Android utilisera Google Play Billing.
