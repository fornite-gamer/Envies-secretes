# DomVibe Premium — préparation Verotel

## État actuel

Verotel est **préparé mais pas activé**, en plus de CCBill qui reste
aussi désactivé.

- Prix préparé : **14,99 $ / 30 jours**.
- Devise préparée : **CAD**, à confirmer avec Verotel.
- Aucun compte marchand Verotel n'est branché.
- Aucune carte n'est collectée.
- Aucun renouvellement automatique n'est actif.
- Les boutons Premium CCBill et Verotel restent désactivés.
- Premium peut encore être donné manuellement par l'administration ou
  gagné par la récompense Défis.

Ne jamais envoyer dans le clavardage, GitHub ou le navigateur :

- mot de passe Verotel / Control Center;
- clé de signature FlexPay;
- clé Supabase secrète ou `service_role`;
- numéro de carte;
- pièce d'identité, adresse légale ou coordonnées bancaires.

La clé de signature FlexPay ira seulement dans **Supabase > Edge
Functions > Secrets**, au moment de l'activation, par le responsable
du compte.

## Frais Verotel Basic à confirmer par écrit

Chiffres publics repérés le 2026-12-29, **à confirmer dans le contrat
avant de signer ou de payer quoi que ce soit** :

- compte **Basic** : environ **500 € par année** de frais
  d'enregistrement Visa/Mastercard et de conformité;
- environ **15,5 %** par transaction;
- environ **+1,5 point** sur les renouvellements (rebills), soit
  environ 17 % sur un renouvellement;
- **réserve roulante de 10 % pendant 6 mois** sur tous les comptes;
- renouvellement annuel possiblement sans frais si le volume atteint
  au moins 100 € par semaine à la date de renouvellement;
- pas de frais de chargeback/remboursement annoncés, mais surcharge
  possible si le ratio de chargebacks atteint 1 %.

Exemple sur 14,99 $ avant taxes et avant le frais annuel :

- premier paiement à 15,5 % : il reste environ **12,67 $**;
- renouvellement à environ 17 % : il reste environ **12,44 $**;
- la réserve de 10 % retient temporairement environ 1,50 $ par
  paiement pendant 6 mois.

Demander par écrit à Verotel, avant signature :

- [ ] frais exacts Basic : pourcentage, rebills, frais annuel,
      renouvellement, surcharges chargeback;
- [ ] réserve : pourcentage, durée, libération après fermeture;
- [ ] délais et méthode de versement vers le Canada, devise de
      versement et frais de change;
- [ ] devise de vente CAD acceptée et taxes canadiennes;
- [ ] descripteur bancaire affiché au membre;
- [ ] politique de remboursement et d'annulation;
- [ ] pays de membres acceptés/refusés;
- [ ] vérification d'âge et modération exigées par Visa/Mastercard;
- [ ] marque/host FlexPay à utiliser : Verotel
      (`secure.verotel.com`), CardBilling
      (`secure.billing.creditcard`) ou GayCharge
      (`secure.gaycharge.com`);
- [ ] accès de test ou procédure de transaction test;
- [ ] durée du contrat, résiliation et sort des fonds après fermeture.

## Ce qui est déjà préparé

1. `supabase/verotel.sql` (à exécuter après `ccbill.sql`)
   - généralise le modèle de paiement partagé à CCBill + Verotel;
   - configuration Verotel `enabled = false`;
   - sessions, abonnements, transactions et journal postback
     idempotent sans payload brut ni donnée de carte;
   - activation, renouvellement, prolongation, annulation,
     désannulation, expiration, remboursement partiel/complet et
     chargeback;
   - projection Premium multi-fournisseurs : la période valide la
     plus longue gagne, un accès manuel/récompense plus long est
     préservé;
   - vue Admin sans courriel ni carte.
2. `supabase/functions/verotel-checkout/index.ts`
   - refuse tout si `VEROTEL_ENABLED` n'est pas exactement `true`;
   - valide le JWT du membre côté serveur;
   - crée la session en base;
   - signe la redirection FlexPay v4 `/startorder` en SHA-256 avec
     la clé serveur;
   - `referenceID` et `custom1` = identifiant opaque de session;
   - ne transmet ni courriel ni pseudo à Verotel.
3. `supabase/functions/verotel-postback/index.ts`
   - refuse tout si `VEROTEL_ENABLED` n'est pas exactement `true`;
   - vérifie la signature SHA-256 du postback GET et le `shopID`;
   - événements en liste blanche : `initial`, `rebill`, `extend`,
     `cancel`, `uncancel`, `expiry`, `credit`, `chargeback`,
     `downgrade`, `upgrade`;
   - prix/devise/période/session revérifiés en SQL;
   - répond HTTP 200 texte `OK` après traitement;
   - ne conserve pas le payload brut ni `truncatedPAN`.
4. Interface Premium
   - choix **Verotel** et **CCBill**, tous deux désactivés;
   - aucun lien de paiement externe actif;
   - texte honnête : compte, configuration et postback à terminer.

## Décisions à confirmer avant la demande Verotel

- [ ] Devise réelle : CAD ou USD.
- [ ] 14,99 $ taxes incluses ou taxes ajoutées.
- [ ] Taxes canadiennes applicables et inscription requise.
- [ ] Nom légal / entreprise et nom affiché sur le relevé bancaire.
- [ ] Politique de remboursement exacte.
- [ ] Annulation : accès jusqu'à la fin des 30 jours déjà payés.
- [ ] Pays acceptés et pays refusés.
- [ ] Âge et vérification d'âge exigés par Verotel et les réseaux
      de cartes.
- [ ] Modération des photos publiques/privées et délais de traitement
      des plaintes exigés par Visa/Mastercard.
- [ ] Texte final des conditions, confidentialité, annulation et
      remboursement.
- [ ] Frais Basic, réserve, versements et frais de change confirmés
      par écrit (voir ci-dessus).

## Étapes du responsable — compte Verotel Basic

Faire une étape à la fois et envoyer une capture quand l'écran suivant
dépend de ce qui est affiché. Ne pas photographier un mot de passe,
une pièce d'identité, une adresse ou un compte bancaire.

1. Aller sur le site officiel de Verotel et choisir la demande de
   compte **Basic** / **Apply for BASIC** si ce libellé est affiché.
2. Décrire honnêtement le service :
   - application de rencontres 18+ entre hommes adultes;
   - domination seulement entre adultes consentants;
   - profils et médias modérés;
   - aucune prostitution ni escorte;
   - abonnement Premium numérique de 14,99 $ / 30 jours;
   - site `https://enviessecretes.app/`.
3. Fournir seulement à Verotel les informations légales, d'identité,
   d'entreprise et bancaires demandées.
4. Demander la confirmation écrite des frais et conditions listés
   ci-dessus avant de signer ou de payer le frais annuel.
5. Attendre l'approbation écrite avant de brancher quoi que ce soit.

## Étapes après approbation Verotel

Le `shopID` n'est pas un mot de passe, mais la clé de signature
FlexPay est un secret serveur.

1. Dans le Control Center, créer le site/website FlexPay réservé à
   DomVibe Premium et noter le **shopID**.
2. Récupérer la **clé de signature FlexPay** du site. La saisir
   seulement dans les secrets Supabase Edge Functions.
3. Configurer dans le Control Center :
   - Postback URL : l'URL Supabase de `verotel-postback`;
   - Success URL : `https://enviessecretes.app/?paiement=verotel-retour`
   - Decline URL : `https://enviessecretes.app/?paiement=verotel-refuse`
   - Ces retours navigateur affichent seulement un message; ils ne
     donnent jamais Premium. Seul le postback signé active Premium.
4. Confirmer avec Verotel :
   - version des postbacks et champs exacts;
   - `referenceID` et `custom1` retournés tels quels;
   - fuseau horaire des dates `nextChargeOn` / `expiresOn`
     (le code préparé les lit en fin de journée UTC);
   - liste d'adresses IP d'envoi des postbacks
     (`https://www.verotel.com/static/nats/proxy-ips.txt`);
   - comportement des retries de rebill et de l'événement `extend`;
   - remboursement partiel (`credit` avec
     `subscriptionPhase = normal`) et complet (`terminated`);
   - procédure de test sans vraie carte, si disponible.
5. Déployer les deux Edge Functions Supabase préparées.
6. Ajouter les secrets Supabase Edge Functions :
   - `VEROTEL_SHOP_ID`
   - `VEROTEL_SIGNATURE_KEY`
   - `VEROTEL_HOST` seulement si Verotel confirme CardBilling ou
     GayCharge; sinon laisser `secure.verotel.com`
   - `VEROTEL_POSTBACK_IPS` seulement avec la liste officielle à jour
   - garder `VEROTEL_ENABLED=false` pendant les tests de configuration.
7. Exécuter `supabase/ccbill.sql` si ce n'est pas déjà fait, puis
   `supabase/verotel.sql`, puis `supabase/verification.sql`.
8. Tester avec l'environnement de test de Verotel ou une vraie
   transaction contrôlée seulement si Verotel l'exige :
   - vente initiale réussie;
   - postback renvoyé deux fois : aucun doublon;
   - renouvellement (`rebill`);
   - prolongation (`extend`) et retry de rebill;
   - annulation : accès jusqu'à la fin payée;
   - désannulation (`uncancel`);
   - expiration;
   - remboursement partiel et complet;
   - chargeback simulé si Verotel le permet;
   - membre déjà Premium manuel/récompense ou CCBill plus long;
   - profil suspendu ou non approuvé;
   - signature invalide et mauvais `shopID` refusés.
9. Seulement après ces tests :
   - passer `payment_provider_config.enabled` à `true` pour
     `verotel` en SQL;
   - passer le secret Edge `VEROTEL_ENABLED` à `true`;
   - publier l'interface avec le bouton Verotel actif;
   - surveiller les premiers postbacks et transactions.
   - CCBill peut rester désactivé; n'activer les deux que si le choix
     fournisseur est voulu en production.

## Règles d'accès préparées

- **Vente initiale (`initial`)** : Premium activé seulement après
  postback signé et prix/devise/période/session valides.
- **Renouvellement (`rebill`)** : période prolongée sans doublon.
- **Prolongation (`extend`)** : fin de période repoussée, jamais
  raccourcie.
- **Annulation (`cancel`)** : plus de renouvellement; accès jusqu'à
  la fin payée.
- **Désannulation (`uncancel`)** : renouvellement réactivé.
- **Expiration (`expiry`)** : accès payé terminé.
- **Remboursement partiel (`credit`, phase `normal`)** : journalisé,
  accès inchangé.
- **Remboursement complet / chargeback** : accès payé retiré
  immédiatement; un accès manuel/récompense ou CCBill plus long
  n'est pas retiré par Verotel.
- **Doublon de postback** : reconnu et ignoré, réponse `OK`.
- **Retour navigateur** : ne donne jamais Premium à lui seul.
- **`downgrade` / `upgrade`** : non offerts par DomVibe, journalisés
  sans changement d'accès et à vérifier par l'administration.

## Android et iOS

Verotel préparé ici concerne le **site web**.

- Android Google Play : utiliser Google Play Billing pour un abonnement
  vendu dans l'application Android; ne pas diriger vers Verotel pour
  contourner les règles Google.
- iOS App Store : utiliser les achats intégrés Apple pour un abonnement
  vendu dans l'application iOS.
