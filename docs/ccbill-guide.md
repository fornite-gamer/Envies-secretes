# DomVibe Premium — préparation CCBill

## État actuel

CCBill est **préparé mais pas activé**.

- Prix préparé : **14,99 $ / 30 jours**.
- Devise préparée : **CAD**, à confirmer avec CCBill.
- Aucun compte marchand CCBill n'est branché.
- Aucune carte n'est collectée.
- Aucun renouvellement automatique n'est actif.
- Le bouton Premium reste désactivé.
- Premium peut encore être donné manuellement par l'administration ou
  gagné par la récompense Défis.

Ne jamais envoyer dans le clavardage, GitHub ou le navigateur :

- mot de passe CCBill;
- salt / encryption key CCBill;
- secret webhook;
- clé Supabase secrète ou `service_role`;
- numéro de carte;
- pièce d'identité, adresse légale ou coordonnées bancaires.

Les secrets CCBill iront seulement dans **Supabase > Edge Functions >
Secrets**, au moment de l'activation, par le responsable du compte.

## Ce qui est déjà préparé

1. `supabase/ccbill.sql`
   - configuration `enabled = false`;
   - sessions de paiement liées à un membre approuvé;
   - abonnements CCBill séparés;
   - transactions sans donnée de carte;
   - journal webhook idempotent sans payload brut;
   - activation, renouvellement, échec, annulation, expiration,
     remboursement, chargeback, void et return;
   - conservation d'un accès manuel/récompense plus long;
   - vue Admin sans courriel ni carte.
2. `supabase/functions/ccbill-checkout/index.ts`
   - refuse tout si `CCBILL_ENABLED` n'est pas exactement `true`;
   - valide le JWT du membre côté serveur;
   - crée la session en base;
   - signe le prix FlexForms Dynamic Pricing avec le salt serveur;
   - ne transmet ni courriel ni pseudo à CCBill.
3. `supabase/functions/ccbill-webhook/index.ts`
   - refuse tout si `CCBILL_ENABLED` n'est pas exactement `true`;
   - exige un secret webhook serveur d'au moins 32 caractères;
   - vérifie compte, sous-compte et type d'événement;
   - normalise JSON ou formulaire;
   - laisse SQL revérifier prix, devise, session, membre et abonnement;
   - ne conserve pas le payload brut.
4. Interface Premium
   - bouton **Paiement CCBill bientôt disponible**, désactivé;
   - aucun lien de paiement externe actif;
   - texte honnête : compte, configuration et webhook à terminer.

## Décisions à confirmer avant la demande CCBill

- [ ] Devise réelle : CAD ou USD.
- [ ] 14,99 $ taxes incluses ou taxes ajoutées.
- [ ] Taxes canadiennes applicables et inscription requise.
- [ ] Nom légal / entreprise et nom affiché sur le relevé bancaire.
- [ ] Politique de remboursement exacte.
- [ ] Annulation : accès jusqu'à la fin des 30 jours déjà payés.
- [ ] Pays acceptés et pays refusés.
- [ ] Âge et vérification d'âge exigés par CCBill et les réseaux de cartes.
- [ ] Modération des photos publiques/privées et délais de traitement
      des plaintes exigés par Visa/Mastercard.
- [ ] Texte final des conditions, confidentialité, annulation et
      remboursement.
- [ ] Frais CCBill, frais annuels Visa/Mastercard, réserve, délais de
      versement, frais de remboursement et de chargeback.

## Étapes du responsable — compte CCBill

Faire une étape à la fois et envoyer une capture quand l'écran suivant
dépend de ce qui est affiché. Ne pas photographier un mot de passe,
une pièce d'identité, une adresse ou un compte bancaire.

1. Aller sur le site officiel de CCBill et choisir la demande de compte
   marchand / **Become a Merchant** si ce libellé est affiché.
2. Décrire honnêtement le service :
   - application de rencontres 18+ entre hommes adultes;
   - domination seulement entre adultes consentants;
   - profils et médias modérés;
   - aucune prostitution ni escorte;
   - abonnement Premium numérique de 14,99 $ / 30 jours;
   - site `https://enviessecretes.app/`.
3. Fournir seulement à CCBill les informations légales, d'identité,
   d'entreprise et bancaires demandées.
4. Demander par écrit :
   - frais par transaction;
   - frais annuels Visa/Mastercard;
   - réserve et délai de versement;
   - frais de remboursement et chargeback;
   - devise CAD et taxes;
   - descripteur bancaire;
   - exigences de vérification d'âge et de modération;
   - accès de test ou procédure de transaction test.
5. Attendre l'approbation écrite avant de brancher quoi que ce soit.

## Étapes après approbation CCBill

Ces étapes demandent les identifiants du compte marchand. Les numéros
de compte/sous-compte et Flex ID ne sont pas des mots de passe, mais le
salt et le secret webhook sont des secrets serveur.

1. Créer un **sous-compte récurrent** réservé à DomVibe Premium.
2. Demander à CCBill d'activer **Dynamic Pricing** sur ce sous-compte.
3. Obtenir ou définir le **salt / encryption key** avec CCBill.
   Le saisir seulement dans les secrets Supabase Edge Functions.
4. Créer un flux **FlexForms** pour Premium 14,99 $ / 30 jours.
5. Configurer les retours navigateur :
   - Approval URL : `https://enviessecretes.app/?paiement=ccbill-retour`
   - Denial URL : `https://enviessecretes.app/?paiement=ccbill-refuse`
   - Ces retours affichent seulement un message; ils ne donnent
     jamais Premium.
6. Déployer les deux Edge Functions Supabase préparées.
7. Configurer le webhook CCBill vers l'URL Supabase de
   `ccbill-webhook`, avec le secret serveur dans l'en-tête si possible,
   sinon dans le paramètre `secret` de l'URL configurée chez CCBill.
8. Activer ces événements, dans la version recommandée par CCBill :
   - `NewSaleSuccess`
   - `NewSaleFailure`
   - `RenewalSuccess`
   - `RenewalFailure`
   - `Cancellation`
   - `Expiration`
   - `Refund`
   - `Chargeback`
   - `Void`
   - `Return`
9. Confirmer avec CCBill :
   - noms exacts des champs JSON;
   - champ personnalisé `domvibe_checkout_id` retourné au webhook;
   - `responseDigest` ou autre signature disponible;
   - DataLink / API de réconciliation;
   - adresses IP d'envoi des webhooks;
   - dates de début/fin de période et prochain renouvellement.
10. Ajouter les secrets Supabase Edge Functions :
    - `CCBILL_ACCOUNT`
    - `CCBILL_SUBACCOUNT`
    - `CCBILL_FLEX_ID`
    - `CCBILL_SALT`
    - `CCBILL_CURRENCY_CODE` (`124` pour CAD, à confirmer)
    - `CCBILL_WEBHOOK_SECRET` (aléatoire, au moins 32 caractères)
    - garder `CCBILL_ENABLED=false` pendant les tests de configuration.
11. Exécuter `supabase/ccbill.sql`, puis `supabase/verification.sql`.
12. Tester avec le compte test de CCBill ou une vraie transaction
    contrôlée seulement si CCBill l'exige :
    - vente réussie;
    - webhook renvoyé deux fois : aucun doublon;
    - renouvellement;
    - échec de renouvellement;
    - annulation : accès jusqu'à la fin payée;
    - expiration;
    - remboursement complet et partiel;
    - chargeback simulé si CCBill le permet;
    - membre déjà Premium manuel/récompense;
    - profil suspendu ou non approuvé.
13. Seulement après ces tests :
    - passer `payment_provider_config.enabled` à `true` en SQL;
    - passer le secret Edge `CCBILL_ENABLED` à `true`;
    - publier l'interface avec le bouton actif;
    - surveiller les premiers webhooks et transactions.

## Règles d'accès préparées

- **Vente réussie** : Premium activé seulement après webhook authentifié
  et prix/devise/session valides.
- **Renouvellement réussi** : période prolongée sans doublon.
- **Échec de renouvellement** : statut `past_due`; accès seulement
  jusqu'à la fin déjà payée.
- **Annulation** : plus de renouvellement; accès jusqu'à la fin payée.
- **Expiration** : accès payé terminé.
- **Remboursement partiel** : journalisé, accès inchangé.
- **Remboursement complet / chargeback / void / return** : accès payé
  retiré immédiatement; un accès manuel/récompense préservé plus long
  n'est pas retiré par CCBill.
- **Doublon webhook** : reconnu et ignoré.
- **Retour navigateur** : ne donne jamais Premium à lui seul.

## Android et iOS

CCBill préparé ici concerne le **site web**.

- Android Google Play : utiliser Google Play Billing pour un abonnement
  vendu dans l'application Android; ne pas diriger vers CCBill pour
  contourner les règles Google.
- iOS App Store : utiliser les achats intégrés Apple pour un abonnement
  vendu dans l'application iOS.
- Le modèle `payment_subscriptions` pourra recevoir plus tard les
  fournisseurs `google_play` et `apple` après une migration séparée.
