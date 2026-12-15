# Poteau Teck — Gestion de location

Application **Flutter hors connexion** pour **ETS Poteau Teck** (Savè, Bénin) :
location de matériels de construction, vente de teck, devis, factures, stock,
paiements, retours, alertes, bilans et notes.

Le frontend est complet et autonome : **aucun backend n'est nécessaire**.
Les données restent sur l'appareil (Hive / IndexedDB) et chaque entité possède
un UUID. Un backend Laravel 13 + MongoDB (dossier `backend/`) peut être activé
au build pour la synchronisation multi-appareils et les comptes employés
nominatifs.

---

## 1. Aperçu

| Écran | Aperçu |
| --- | --- |
| Connexion | `screens/01_login.png` |
| Accueil mobile | `screens/105_home_data_phone.png` |
| Accueil desktop | `screens/104_home_data_desktop.png` |
| Matériels desktop | `screens/103_materials_grid_desktop.png` |
| Facture A4 | `screens/21_document_detail.png` |
| PDF | `screens/23_pdf_preview.png` |
| Bilans | `screens/36_bilans.png` |
| Thème sombre | `screens/53_home_dark.png` |

---

## 2. Livrables

| Livrable | Emplacement |
| --- | --- |
| Code source Flutter | `D:\gest-stock\poteau_teck` |
| APK Android prêt à installer | `dist\PoteauTeck-1.0.0.apk` |
| Build Web | `build\web` (à servir en HTTP/HTTPS) |
| Captures des écrans | `screens\` |
| Documentation | ce fichier |

---

## 3. Démarrage rapide (Windows)

Le SDK Flutter utilisé pour ce projet se trouve dans
`D:\gest-stock\src\flutter` (Flutter 3.24.5, Dart 3.5.4).

```bat
cd D:\gest-stock\poteau_teck

:: 1. Dépendances
..\src\flutter\bin\flutter.bat pub get

:: 2. Adaptateurs Hive (à relancer après toute modification d'un modèle)
..\src\flutter\bin\dart.bat run build_runner build --delete-conflicting-outputs

:: 3. Aperçu Web dans Chrome
..\src\flutter\bin\flutter.bat run -d chrome

:: 4. Tests métier
..\src\flutter\bin\flutter.bat test
```

### Lancer sur un téléphone Android

1. Activer le **débogage USB** sur le téléphone.
2. Brancher le téléphone, accepter l'autorisation.
3. Vérifier la détection : `flutter devices`.
4. Lancer : `flutter run -d <identifiant_du_téléphone>`.

### Construire l'APK

```bat
..\src\flutter\bin\flutter.bat build apk --release
```

Pour connecter l'application au backend, ajouter l'URL de l'API :

```bat
..\src\flutter\bin\flutter.bat build apk --release ^
  --dart-define=SYNC_BASE_URL=https://api.exemple.bj/api/v1
```

Le fichier est produit ici :

```
build\app\outputs\flutter-apk\app-release.apk
```

Une copie prête à installer est également placée dans
`dist\PoteauTeck-1.0.0.apk`.

Copier l'APK sur le téléphone (ou `adb install -r app-release.apk`) puis
autoriser l'installation de sources inconnues.

> L'APK de développement est signé avec la clé **debug** de Flutter. Pour une
> publication sur le Play Store, créer un keystore et configurer
> `android/app/build.gradle` (section `signingConfigs`).

### Windows desktop (optionnel)

Le build Windows nécessite :

- Visual Studio **Desktop development with C++** (MSVC, CMake, Windows SDK) ;
- le **mode développeur** Windows (liens symboliques des plugins Flutter).

`flutter doctor` indique aujourd'hui que ces deux prérequis manquent sur ce PC.
Les cibles **Android et Web** fonctionnent sans eux.

---

## 4. Codes d'accès et comptes nominatifs

**Mode local (sans serveur)** — deux codes génériques :

| Rôle | Code par défaut |
| --- | --- |
| Propriétaire | `1234` |
| Employé | `5678` |

**Mode synchronisé** — comptes nominatifs :

- Le propriétaire crée dans **Paramètres → Codes d'accès** un compte par
  employé avec son **nom** et un **code personnel unique** (6 à 8 chiffres en
  production). Il peut aussi renommer, changer le code ou désactiver un
  compte.
- Chaque employé se connecte avec son propre code ; son nom est inscrit sur
  les documents, paiements, retours, notes et audits qu'il crée.
- Les empreintes hors ligne de tous les comptes actifs sont copiées sur
  l'appareil à la connexion serveur. Hors ligne, le code saisi identifie le
  compte correspondant (id, nom, rôle). Un compte désactivé disparaît de la
  liste au pull suivant et ses tokens sont révoqués.
- Les codes sont **hachés** (SHA-256 + sel aléatoire) dans
  `flutter_secure_storage` ; ils ne sont jamais stockés en clair.
- Après **5 essais** incorrects, l'accès est bloqué **30 secondes**.
- **Session persistante 7 jours** : après une connexion réussie, fermer ou
  mettre l'application en arrière-plan ne redemande pas le code ; la session
  est restaurée automatiquement pendant 7 jours. Passé ce délai (ou après
  « Se déconnecter »), le code est redemandé.
- Le rappel des codes par défaut disparaît dès qu'un code a été personnalisé.

---

## 5. Fonctionnalités livrées

### Authentification et rôles
- Connexion par code, propriétaire / employé, vérifiée sans internet.
- Droits appliqués dans l'interface et dans les services :
  - le propriétaire gère matériels, bilans, paramètres, codes, suppression et historique ;
  - l'employé crée locations/devis, encaisse, enregistre les retours, ferme les factures,
    gère clients et notes.
- Le propriétaire peut modifier les noms affichés (accueil, journal).

### Matériels et stock
- Ajout, modification, retrait (archivage) et réactivation.
- Une mesure = un matériel distinct.
- Disponible = total − vendu − loué, recalculé à partir des documents.
- Blocage clair en cas de stock insuffisant ; le stock d'une facture en cours
  d'édition est correctement exclu du contrôle.

### Clients
- Particulier ou entreprise, IFU, téléphone, WhatsApp.
- Création automatique depuis un document, sans doublon quand le téléphone
  ou le nom correspond.
- Appel et WhatsApp depuis la fiche.

### Factures et devis
- Même modèle, numérotation séparée `FAC-0001…` / `DEV-0001…`.
- Trois modes de prix par ligne : **par jour**, **unitaire**, **fixe**.
- Ligne **vendue** : sortie définitive du stock, aucun retour.
- Remise en FCFA, caution informative, transport, contacts de chantier
  (maçon, coffreur, transporteur).
- Date de dalle et calcul automatique du **21e jour**.
- Contrat de location facultatif, texte par défaut modifiable par document.
- Aperçu papier et PDF A4 multi-pages, en-tête, pied de page personnalisable,
  signatures.
- Devis → facture avec nouveau numéro et sortie de stock ; le devis d'origine
  reste consultable avec la mention « Déjà transformé ».

### Paiements, retours et fermeture
- Paiements **partiels** datés, plusieurs fois.
- Retours **partiels** par ligne, datés.
- Fermeture uniquement si tout est rendu (hors lignes vendues) et si le reste
  à payer est nul.
- Facture fermée = lecture seule + historique.
- Suppression **douce** (propriétaire, facture fermée) : les bilans et le stock
  ne changent pas.

### Journal des modifications
- Création, paiements, retours, fermeture, transformation, suppression.
- Modification champ par champ (client, dates, remise, lignes…).
- Visible uniquement par le propriétaire.

### Accueil et alertes
- Locations en cours, retours du jour, restes à payer.
- Alertes **Retard** et **21e jour**, calculées sur l'appareil.
- Appel et WhatsApp directement depuis une alerte.

### Bilans (propriétaire)
- Périodes : jour, mois, année ou dates personnalisées.
- Facturé à la date de départ (net de remise), reçu à la date du paiement,
  reste à recevoir.
- Détail par matériel, factures par date et encaissements par date.
- Les documents supprimés restent inclus pour ne pas modifier les bilans passés.

### Notes
- Note libre, datée et signée par son auteur.
- Suppression par le propriétaire ou l'auteur.

### Paramètres
- Identité, logo, activités, adresse, deux téléphones, e-mail, RCCM, IFU.
- Pied de page et texte par défaut du contrat.
- Thème système / clair / sombre.
- Codes d'accès et rétablissement des codes par défaut.
- Version et informations de stockage local.

---

## 6. Règles métier (rappel)

- Tous les montants sont des **entiers FCFA** (jamais de `double`).
- Dates au format **jj/MM/aaaa**, affichage français.
- Durée du contrat = retour prévu − départ.
- 21e jour = date de la dalle + 21 jours (si la dalle est renseignée).
- Retard : facture ouverte, retour prévu dépassé, matériel non entièrement rendu.
- Alerte 21e jour : facture ouverte, 21e jour atteint, matériel non entièrement rendu.
- La caution n'entre jamais dans les totaux.
- Une ligne vendue n'empêche pas la fermeture.
- Un devis ne touche jamais au stock et n'entre pas dans les bilans.

---

## 7. Architecture

```
lib/
├── main.dart                 # initialisation Hive / intl / go_router
├── app.dart                  # MaterialApp, thèmes, localisation française
├── app_router.dart           # go_router + gardes de rôle
├── core/
│   ├── constants.dart        # constantes, routes, boîtes Hive
│   ├── theme/                # couleurs, typographie Manrope, thèmes clair/sombre
│   └── utils/                # dates, FCFA, validateurs, liens tel/WhatsApp
├── data/
│   ├── models/               # entités Hive + UUID + énumérations
│   ├── repositories/         # interfaces + implémentations Hive
│   └── services/             # stock, documents, PDF, codes, audit, numérotation
├── providers/                # Riverpod (auth, thème, documents, alertes, stock…)
├── features/
│   ├── auth/ home/ shell/
│   ├── documents/            # liste, formulaire, détail, aperçu, PDF, historique
│   ├── materials/ clients/ notes/
│   ├── alerts/ bilans/ settings/
├── widgets/                  # cartes, chips, champs, feuilles, papier A4
└── assets/fonts/             # Manrope (SIL OFL), licence incluse
```

### Données
- **Hive** (IndexedDB sur Web) : matériels, clients, documents, notes,
  journal, mouvements de stock, paramètres.
- **flutter_secure_storage** : codes hachés.
- **UUID** v4 pour chaque entité (prêt pour le backend).
- Les documents embarquent leurs lignes, paiements et retours ; le journal
  est une boîte séparée.

### Synchronisation (optionnelle)

Sans `SYNC_BASE_URL`, l'application reste exactement locale et n'effectue
aucun appel réseau.

Avec `--dart-define=SYNC_BASE_URL=https://api.exemple.bj/api/v1` :

- première connexion **en ligne** sur un appareil neuf (les empreintes des
  comptes actifs sont ensuite disponibles pour la connexion hors ligne) ;
- backend Laravel 13 + **MongoDB** (Atlas en production), comptes employés
  nominatifs synchronisés (`user_codes`) et gestion en ligne depuis
  **Paramètres → Codes d'accès** ;
- file d'attente locale (`sync_outbox`) et métadonnées (`sync_meta`) dans des
  boîtes Hive annexes, sans modifier les modèles existants ;
- envoi automatique après une écriture, au retour au premier plan, toutes les
  5 minutes et manuellement depuis **Paramètres → Synchronisation** ;
- reprise avec backoff si le serveur est indisponible ; les opérations en
  erreur définitive sont visibles et peuvent être réessayées ou abandonnées ;
- plages de numéros `FAC`/`DEV` réservées par appareil (200 numéros) ;
  hors ligne, une plage épuisée bloque la création avec un message clair ;
- les PDF peuvent être archivés sur R2 après impression/partage ;
- les conflits de stock, paiements ou numéros sont affichés au propriétaire.

Le contrat serveur est documenté dans
`D:\gest-stock\backend\docs\SYNC.md`. Les tests Flutter couvrent la
sérialisation, le hachage canonique, les plages et les 21 règles métier
existantes. Le backend expose `/users` pour créer, renommer, désactiver les
employés et changer leur code personnel.

### PDF
- Généré **sur l'appareil** avec `pdf` + `printing` (aucun réseau).
- Format A4, en-tête, contrat, bandeau, client/dates, tableau, totaux,
  retours, autres informations, signatures, pied de page répété et pagination.
- Polices Manrope embarquées (rendu identique partout).
- Aperçu, impression, partage natif ; sur le Web, l'impression permet
  d'enregistrer le PDF.

---

## 8. Design system

Direction **« Atelier suisse, chaleur de teck »** : la rigueur d'une grille
suisse, la chaleur du papier crème et la profondeur du vert forêt, sans
renoncer à la lisibilité en extérieur.

- Vert forêt `#1F7A4D`, crème `#F6F5F1`, encre `#1A1A17`, ambre `#A14A00`.
- Manrope 400 → 800, chiffres tabulaires pour tous les montants.
- Cartes blanches à filet 1 px, rayons 18, pas d'ombre superflue.
- Alertes **calmes à zéro** (surface + coche) et **fortes** dès qu'un
  compteur est actif (rouge/ambre plein).
- Navigation : tiroir sur téléphone, barre latérale fixe 272 px dès 1024 px ;
  FAB rond sur mobile, étendu sur desktop.
- Grilles responsives : 1 colonne sur téléphone, 2 colonnes dès 370–390 px
  par carte ; accueil en 2 colonnes dès 900 px de contenu.
- Compteurs animés 550 ms, désactivés en mouvement réduit ; barres de stock
  350 ms ; état sélectionné 180 ms.
- Sémantique de bouton sur les cartes/tuiles cliquables, erreurs inline
  dans les feuilles, cibles ≥ 48 dp, contrastes AA.

Le détail des jetons, composants, règles responsive et anti-patterns est dans
**`design-system/poteau-teck/MASTER.md`**, avec une déclinaison
`pages/dashboard.md` pour l'accueil.

---

## 9. Tests et contrôle qualité

```bat
..\src\flutter\bin\flutter.bat test
```

Les tests couvrent :

- les trois modes de prix ;
- les retours partiels et lignes vendues ;
- remise, caution, paiements, reste à payer ;
- durée, 21e jour, retards et alertes ;
- disponibilité du stock et blocage ;
- bilans (périodes, devis exclus, documents supprimés inclus) ;
- formatage FCFA.

Des parcours UI automatisés (Playwright + Chrome) sont conservés dans
`tool/`. Les scénarios de synchronisation sont
`tool/sync_e2e.py` (matériel), `tool/sync_document_e2e.py` (facture),
`tool/sync_employee_pull_test.py` (deuxième appareil) et
`tool/sync_offline_test.py` (création hors ligne puis reprise). Les captures
sont dans `screens/`. Ils ont servi à vérifier :

- connexion propriétaire et navigation ;
- création de matériels ;
- facture avec ligne au jour, paiement partiel, retour, fermeture ;
- devis → facture et impact stock/bilans ;
- thème sombre, codes d'accès, clients, notes ;
- PDF et aperçu A4.

---

## 10. Points à confirmer / limites connues

1. **Backend optionnel** : l'application reste utilisable sans serveur. Le
   backend Laravel 13 + MongoDB est développé dans `D:\gest-stock\backend`
   (API `/api/v1`, synchronisation push/pull, comptes nominatifs, tests) ; la
   connexion se fait au build avec `SYNC_BASE_URL`. Le déploiement officiel
   Render + Atlas + R2 est l'étape suivante.
2. **Droits de l'employé** : conformément aux hypothèses du cahier des charges,
   l'employé peut fermer une facture, voir les notes et gérer les clients.
   Il ne peut pas supprimer, voir l'historique, les bilans, les paramètres ni
   modifier les matériels.
3. **Numérotation** : suites locales FAC/DEV. La réservation de plages par
   appareil (`number_ranges`) sera à brancher avec le backend.
4. **Une seule date de retour prévue** par facture ; les retours partiels
   restent possibles par ligne.
5. **Remise en FCFA** uniquement (pas de pourcentage).
6. **Notifications application fermée** non incluses ; les compteurs d'alertes
   dans l'application sont garantis.
7. **Windows desktop** non compilé sur ce poste : charge de travail C++ de
   Visual Studio et mode développeur manquants. Android et Web fonctionnent.
8. **Web + stockage sécurisé** : `flutter_secure_storage` nécessite HTTPS ou
   `localhost`. En production Web, servir en HTTPS.
9. **Fuseau horaire** : les dates utilisent le fuseau de l'appareil
   (Africa/Porto-Novo sur le téléphone cible).
10. **Suppression douce** : pas d'écran de corbeille ; les documents supprimés
    ne sont plus visibles mais restent dans les calculs.

---

## 11. Installation de l'environnement (mémo)

L'environnement est déjà installé sur ce PC. Pour une nouvelle machine :

1. Installer **Flutter** (SDK stable) et l'ajouter au `PATH`.
2. Installer **Android Studio** + SDK Android (plateforme 35, build-tools 34
   ou plus récent ; Gradle installe automatiquement la version requise).
3. Vérifier Java 17+ (`java -version`).
4. Exécuter `flutter doctor` et accepter les licences :
   `flutter doctor --android-licenses`.
5. Pour le Web : Chrome suffit.
6. Pour Windows desktop : installer la charge de travail **Desktop development
   with C++** et activer le **mode développeur** Windows.
7. Dans le projet : `flutter pub get`, puis lancer.

---

## 12. Sources et ressources

- `cahier de charge/cahier-des-charges-technique-v1.docx`
- `cahier de charge/Maquette mobile – Poteau Teck.html`
- `cahier de charge/WhatsApp Image 2026-10-30 at 06.52.37.jpeg` (facture papier)
- Police **Manrope** — SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).

---

*Application réalisée pour ETS Poteau Teck · Savè, Bénin.*
