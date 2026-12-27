# Envies secrètes — Android / TWA (Bubblewrap)

Configuration de départ pour emballer la PWA **https://enviessecretes.app/** en application Android avec une **Trusted Web Activity (TWA)**, générée par **Bubblewrap**.

> État actuel : **préparation seulement**. Aucun AAB n'est produit, aucun compte Google n'est créé, rien n'est publié sur GitHub ou Google Play, et aucune clé de signature n'existe dans ce dossier.

## Fichiers de ce dossier

| Fichier | Rôle |
|---|---|
| `twa-manifest.json` | Configuration Bubblewrap de départ. Le champ `signingKey` contient seulement des repères `[A_COMPLETER_LOCALEMENT...]` : aucun chemin de clé réel, aucun mot de passe. |
| `assetlinks.modele.json` | **Modèle** Digital Asset Links. ⚠️ **Ne pas publier tel quel** dans `.well-known/` : l'empreinte SHA-256 doit d'abord être remplacée par la vraie empreinte **Play App Signing** (voir étape 6). |
| `README.md` | Ce guide. |

## Choix de configuration

- **`packageId` : `app.enviessecretes.twa`**
  - Justification : domaine inversé de `enviessecretes.app` (`app.enviessecretes`), plus le suffixe `.twa` qui indique l'enveloppe Android de la PWA.
  - ⚠️ **Permanent** : une fois l'application publiée sur Google Play avec ce `packageId`, il ne peut plus être changé. Le confirmer avant le premier envoi.
- **Nom / nom du lanceur** : `Envies secrètes` (même nom que la PWA).
- **Manifeste web** : `https://enviessecretes.app/manifest.webmanifest`.
- **Couleurs** : fond nuit `#120607` pour le thème, la barre de navigation et l'écran de démarrage, comme la PWA; l'accent rouge vient de l'icône flamme actuelle.
- **Affichage** : `standalone`, **orientation portrait**.
- **Icônes** : `icon-512.png` et `icon-maskable-512.png` déjà servies par le site.
- **Notifications** : `enableNotifications: false`, car les notifications push ne sont pas branchées. Ne l'activer que le jour où elles fonctionnent vraiment, avec la permission Android correspondante.
- **Repli (`fallbackType: customtabs`)** : si la vérification Digital Asset Links échoue, le contenu s'ouvre dans un onglet Chrome personnalisé **avec barre d'adresse visible**. C'est un symptôme utile : barre d'adresse visible = asset links à corriger (étape 6), pas un bogue de la PWA.
- **Version de départ** : `appVersionName 1.0.0`, `appVersionCode 1`. Augmenter `appVersionCode` à chaque nouvel envoi sur Play.

## Blocage actuel sur cette machine (vérifié le 2026-12-27)

| Outil | État |
|---|---|
| Node.js | ✅ Présent : `v24.22.1` |
| Java / JDK | ❌ Absent : `java: command not found` |
| Android SDK | ❌ Absent : `ANDROID_HOME` vide, `sdkmanager` introuvable |
| `keytool` (création de clé) | ❌ Absent (il vient avec le JDK) |
| Bubblewrap | ❌ Non installé |

**Conséquence exacte : impossible de générer un AAB ici sans installation.** Bubblewrap a besoin d'un JDK et du SDK Android pour compiler et signer. Aucune installation n'a été faite dans cette tâche; les étapes ci-dessous sont à suivre sur la machine de build choisie.

## Étape 1 — Installer les outils (machine de build)

1. **Node.js LTS** (déjà présent ici en version 24; sinon https://nodejs.org).
2. **JDK 17 LTS** (par exemple Eclipse Temurin 17). Vérifier :

   ```bash
   java -version
   keytool -help
   ```

3. **Android SDK**, au choix :
   - **Le plus simple** : installer **Android Studio** (https://developer.android.com/studio), ouvrir le SDK Manager et installer les *Android SDK Command-line Tools*, la plateforme Android visée et les *Build-Tools* récents.
   - **Sans Android Studio** : télécharger les *Command line tools only* depuis la même page, puis accepter les licences :

     ```bash
     sdkmanager --licenses
     sdkmanager "platform-tools" "build-tools;<version récente>" "platforms;android-<API visée>"
     ```

4. **Variables d'environnement** (adapter les chemins à la machine; exemple Linux/macOS) :

   ```bash
   export JAVA_HOME="<chemin du JDK 17>"
   export ANDROID_HOME="<chemin du SDK Android>"
   export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
   ```

5. **Bubblewrap** :

   ```bash
   npm install -g @bubblewrap/cli
   bubblewrap doctor
   ```

   `bubblewrap doctor` vérifie le JDK et le SDK et signale ce qui manque. Selon la version, Bubblewrap peut proposer de télécharger lui-même un JDK et le SDK Android au premier lancement; accepter seulement si les chemins proposés sont compris et notés.

## Étape 2 — Préparer le projet Android hors du dépôt du site

Le projet Android généré et la clé d'upload ne doivent **jamais** vivre dans le dépôt GitHub du site.

```bash
mkdir -p ~/envies-secretes-android
cd ~/envies-secretes-android
cp <chemin-du-site>/android/twa-manifest.json .
```

Puis, **dans cette copie locale seulement**, remplacer dans `twa-manifest.json` :

- `signingKey.path` : chemin local du fichier de clé d'upload (étape 3), par exemple `/home/<utilisateur>/cles/envies-secretes-upload.keystore` — hors de tout dépôt Git.
- `signingKey.alias` : l'alias choisi à la création de la clé.

Ne jamais remettre cette copie remplie dans le dépôt, et ne jamais y écrire de mot de passe : Bubblewrap demande les mots de passe au moment du build, dans le terminal.

## Étape 3 — Créer la clé d'upload (une seule fois, par l'équipe)

⚠️ Cette étape crée un secret. Elle doit être faite par la personne responsable du compte Google Play, sur sa machine, **jamais dans un chat, jamais dans GitHub**.

```bash
mkdir -p ~/cles
keytool -genkeypair -v \
  -keystore ~/cles/envies-secretes-upload.keystore \
  -alias envies-secretes-upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

- Choisir des mots de passe forts et les garder dans un gestionnaire de mots de passe.
- **Sauvegarde chiffrée** du fichier `.keystore` à au moins deux endroits sûrs. Sans la clé d'upload ni les mots de passe, les mises à jour deviennent très compliquées (Google peut réinitialiser une clé d'upload perdue via le support Play, mais c'est lent et jamais garanti d'avance).
- Ajouter par précaution ces motifs au `.gitignore` de tout dépôt de travail : `*.keystore`, `*.jks`, `key.properties`, `local.properties`.

> Alternative : `bubblewrap build` propose de créer la clé si elle n'existe pas. Dans ce cas, vérifier où le fichier est créé et le déplacer hors du dépôt, puis mettre à jour `signingKey.path` dans la copie locale.

## Étape 4 — Initialiser et générer l'AAB

Dans le dossier local du projet Android (étape 2) :

```bash
# Option A : partir du twa-manifest.json préparé ici, puis synchroniser le projet
bubblewrap update

# Option B : régénérer depuis le manifeste web en ligne, puis comparer avec twa-manifest.json
bubblewrap init --manifest=https://enviessecretes.app/manifest.webmanifest

# Valider la PWA et la configuration avant de compiler
bubblewrap validate --manifest=https://enviessecretes.app/manifest.webmanifest

# Compiler l'AAB signé (demande les mots de passe de la clé dans le terminal)
bubblewrap build
```

Résultats attendus dans le dossier du projet :

- `app-release-bundle.aab` → le fichier à envoyer sur Google Play.
- `app-release-signed.apk` → pour tester directement sur un téléphone avant l'envoi.

### Cible API Android — à vérifier au moment du build

Google relève chaque année le niveau d'API cible minimal exigé pour les nouvelles applications et les mises à jour. **Ne pas figer un chiffre ici** : au moment du build,

1. vérifier l'exigence en vigueur dans Play Console / l'aide Google Play (« target API level requirements »);
2. vérifier le `targetSdkVersion` généré par Bubblewrap dans le projet (fichier `app/build.gradle` ou équivalent);
3. si la cible générée est trop basse, mettre à jour Bubblewrap (`npm update -g @bubblewrap/cli`), relancer `bubblewrap update`, puis recompiler et retester.

## Étape 5 — Google Play et Play App Signing

1. Créer le compte développeur Google Play et la fiche de l'application (voir `../google-play/fiche.md`). **[À COMPLÉTER : nom du développeur, courriel de soutien, politique de confidentialité, pays/régions.]**
2. Envoyer l'AAB d'abord en **test interne** (ou test fermé), pas directement en production.
3. **Activer Play App Signing** (proposé par défaut pour les nouvelles applications) : Google garde la vraie clé de signature de l'application; la clé créée à l'étape 3 devient seulement la **clé d'upload**.
4. Lancement recommandé **sans achat intégré** : le Premium affiché à 14,99 $/mois n'est pas encore branché à un paiement. Si Premium est vendu plus tard dans l'application Android, passer par **Google Play Billing** et mettre la fiche à jour avant la vente.

## Étape 6 — Empreinte SHA-256 et assetlinks.json

La TWA ne s'affiche en plein écran, sans barre d'adresse, que si le site prouve le lien avec l'application Android signée par Google.

1. Dans **Play Console** : application → **Version** (Release) → **Configuration** (Setup) → **Intégrité de l'application** (App integrity) → **Certificat de la clé de signature de l'application** (App signing key certificate).
2. Copier l'**empreinte SHA-256** de ce certificat. ⚠️ C'est l'empreinte **Play App Signing**, pas celle de la clé d'upload locale. (Pour un test local avec l'APK signé par la clé d'upload, on peut ajouter temporairement une deuxième empreinte — celle de la clé d'upload, obtenue avec `keytool -list -v -keystore <fichier> -alias <alias>` — puis la retirer si elle n'est plus nécessaire.)
3. Partir de `assetlinks.modele.json`, remplacer `[À REMPLACER par empreinte Play App Signing]` par la vraie empreinte, et garder le `package_name` `app.enviessecretes.twa`.
4. Publier le résultat à l'adresse exacte :

   ```text
   https://enviessecretes.app/.well-known/assetlinks.json
   ```

   - Accessible en HTTPS, sans connexion, sans redirection, avec un contenu JSON valide.
   - ⚠️ **Ne jamais publier `assetlinks.modele.json` tel quel** : avec le repère `[À REMPLACER...]`, la vérification échoue et l'application retombe en onglet Chrome avec barre d'adresse.
   - Cette publication touche le site : c'est une étape séparée, à faire seulement quand la vraie empreinte existe.
5. Vérifier avec l'outil Digital Asset Links de Google (générateur/vérificateur officiel) que la déclaration est lue correctement pour `enviessecretes.app` et `app.enviessecretes.twa`.

## Étape 7 — Tester la TWA plein écran

1. Installer la version de test interne depuis Google Play sur un téléphone Android réel (c'est la seule façon de tester la signature Play App Signing de bout en bout).
2. Ouvrir l'application : elle doit s'ouvrir **en plein écran, sans barre d'adresse**, avec l'écran de démarrage nuit et la flamme.
3. Si la barre d'adresse apparaît :
   - vérifier que `https://enviessecretes.app/.well-known/assetlinks.json` répond bien et contient la bonne empreinte Play App Signing et le bon `package_name`;
   - vider les données de Chrome sur le téléphone (une vérification ratée peut rester en cache), puis réinstaller l'application;
   - attendre quelques minutes après la publication du fichier, le temps de la propagation.
4. Tester les parcours essentiels dans l'application installée : connexion, Découverte, match, chat privé, signalement/blocage, photos publiques et privées, et le compte test des réviseurs (voir la fiche Google Play).
5. Tester aussi le retour Android, la rotation (portrait imposé), l'ouverture des liens externes et le comportement sans connexion.

## Règles de sécurité à garder

- Clé d'upload et mots de passe : **hors GitHub, hors chat, hors courriel**; gestionnaire de mots de passe + sauvegarde chiffrée seulement.
- Le `twa-manifest.json` du dépôt garde ses repères `[A_COMPLETER_LOCALEMENT...]`; seule la copie locale du projet Android contient le vrai chemin de clé.
- Ne jamais publier `assetlinks.modele.json` sans avoir remplacé l'empreinte.
- Aucun achat intégré au lancement; Google Play Billing obligatoire si Premium est vendu dans l'application Android plus tard.
- Recompter/vérifier la fiche, la classification 18+ et la section Sécurité des données à chaque changement de fonction.

## Informations encore manquantes

- [ ] Machine de build avec JDK 17 + Android SDK + Bubblewrap (blocage actuel ci-dessus).
- [ ] Confirmation définitive du `packageId` `app.enviessecretes.twa` avant premier envoi.
- [ ] Compte développeur Google Play, nom du développeur affiché, courriel de soutien.
- [ ] Clé d'upload créée et sauvegardée par l'équipe (hors dépôt).
- [ ] Empreinte SHA-256 Play App Signing, puis publication de `.well-known/assetlinks.json` sur le site (étape séparée).
- [ ] Niveau d'API cible exigé au moment du build, vérifié dans Play Console.
