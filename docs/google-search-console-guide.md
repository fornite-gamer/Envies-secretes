# DomVibe sur Google — guide Search Console pour Sylvain

Objectif : dire à Google que `enviessecretes.app` t’appartient, lui donner la liste des pages publiques et demander l’indexation. Cela aide Google à découvrir DomVibe, mais **ne garantit ni l’apparition immédiate ni une position dans les résultats**.

## Pages publiques préparées

- Application : https://enviessecretes.app/
- Présentation publique : https://enviessecretes.app/domvibe.html
- Confidentialité : https://enviessecretes.app/confidentialite.html
- Conditions : https://enviessecretes.app/conditions.html
- Suppression de compte : https://enviessecretes.app/suppression-compte.html
- Plan du site : https://enviessecretes.app/sitemap.xml
- Instructions robots : https://enviessecretes.app/robots.txt

Les écrans privés des membres restent derrière la connexion. Ils ne sont pas dans le plan du site. Les dossiers techniques `/supabase/`, `/docs/`, `/google-play/` et `/android/` sont bloqués dans `robots.txt`.

## Étape 1 — Ajouter le domaine dans Google Search Console

1. Ouvre **Google Search Console** : https://search.google.com/search-console
2. Connecte-toi avec ton compte Google.
3. Touche le sélecteur de propriété en haut à gauche, puis **Ajouter une propriété**.
4. Choisis **Domaine** — pas « Préfixe de l’URL ».
5. Écris exactement : `enviessecretes.app`
6. Touche **Continuer**.
7. Google va afficher un enregistrement TXT qui commence par `google-site-verification=`.
8. Touche **Copier** à côté de cette valeur. Garde cet écran ouvert.

Ne m’envoie pas ton mot de passe Google. La valeur TXT de vérification n’est pas un mot de passe, mais tu peux simplement l’ajouter toi-même dans Porkbun avec les étapes suivantes.

## Étape 2 — Ajouter le TXT dans Porkbun

1. Ouvre un nouvel onglet et connecte-toi à **Porkbun**.
2. Va dans **ACCOUNT → Domain Management**.
3. Trouve **enviessecretes.app**.
4. Touche **DNS** sous le domaine.
5. Dans **Add Record**, choisis le type **TXT**.
6. Laisse **Host** complètement vide. N’écris pas `@`, n’écris pas `www` et n’écris pas le domaine complet.
7. Dans **Answer**, colle la valeur complète donnée par Google, par exemple `google-site-verification=...`.
8. Laisse **TTL** à sa valeur par défaut, habituellement `600`.
9. Touche **Add**.

### Très important

- Ajoute un **nouvel** enregistrement TXT.
- Ne supprime et ne modifie pas les enregistrements existants **A**, **CNAME**, **MX** ou les autres **TXT**.
- Les enregistrements du site et du courriel doivent rester exactement comme ils sont.
- Après la vérification, laisse le TXT Google en place. Si tu le retires, Google peut retirer ton accès propriétaire.

## Étape 3 — Vérifier dans Google

1. Retourne dans l’écran Google Search Console gardé ouvert.
2. Touche **Valider** ou **Verify**.
3. Si Google dit que la propriété est validée, continue à l’étape 4.
4. Si Google ne trouve pas encore le TXT, attends quelques minutes puis réessaie. La propagation DNS peut parfois prendre plus longtemps, jusqu’à 48 heures dans les cas lents.
5. Si ça échoue encore, envoie une capture de l’erreur Google et une capture de la ligne TXT dans Porkbun, sans montrer ton mot de passe.

## Étape 4 — Envoyer le plan du site

1. Dans Search Console, ouvre **Sitemaps** dans le menu de gauche.
2. Dans le champ du nouveau sitemap, écris : `sitemap.xml`
3. Touche **Envoyer** ou **Submit**.
4. Le résultat attendu est que Google accepte `https://enviessecretes.app/sitemap.xml`.
5. Envoie une capture du statut affiché.

## Étape 5 — Demander l’indexation des pages principales

Fais ceci une page à la fois :

1. Dans Search Console, touche **Inspection de l’URL** en haut.
2. Colle `https://enviessecretes.app/domvibe.html`, puis touche Entrée.
3. Attends le résultat de Google.
4. Touche **Demander une indexation**.
5. Répète avec `https://enviessecretes.app/`.
6. Envoie une capture si Google affiche une erreur.

Demander une indexation ne force pas Google. Google décide ensuite quand visiter et indexer la page.

## Étape 6 — Vérifier quelques jours plus tard

Dans Search Console :

1. Ouvre **Pages** pour voir les pages indexées et les erreurs.
2. Ouvre **Performances** pour voir les recherches qui montrent DomVibe.
3. Cherche aussi sur Google : `site:enviessecretes.app`
4. Puis cherche : `DomVibe Envies secrètes`

## SafeSearch et contenu 18+

DomVibe est une application de rencontres pour adultes. Google peut donc la filtrer lorsque SafeSearch est activé, même si les pages publiques ne montrent aucune nudité. C’est normal pour ce type de service. Les pages publiques indiquent honnêtement **18+**, le consentement, la modération et l’interdiction de la prostitution.

Ne mets jamais de photo explicite, de profil de membre ou de contenu privé dans les pages publiques pour essayer d’améliorer le classement.

## Quand le domaine DomVibe sera acheté

Si `domvibe.app` est acheté plus tard, il faudra refaire une propriété Search Console pour ce domaine, ajouter son TXT Porkbun, mettre à jour les adresses canoniques, `robots.txt` et `sitemap.xml`, puis rediriger proprement l’ancien domaine. Ne change pas les canoniques avant que le nouveau domaine fonctionne réellement.
