# Poteau Teck — Design System

**Direction : « Atelier suisse, chaleur de teck »**
Un outil de terrain, précis et fiable, avec la chaleur du bois et du papier.
Le vert forêt porte la marque ; la crème évoque le papier ; l'ambre évoque le teck.
Pas de gris industriel générique, pas de dégradés violets : la palette validée
par le client (maquette verte/crème) reste la source de vérité.

> Décision documentée : la proposition générique « industrial grey + safety
> orange / Inter + Playfair » du moteur de design a été écartée. Elle ne
> respectait ni la marque validée, ni la lisibilité en extérieur, ni la
> continuité avec le document A4. Les principes retenus sont le minimalisme
> suisse, la hiérarchie typographique et la rigueur de grille, appliqués à la
> palette Poteau Teck.

---

## 1. Jetons de couleur

### Clair
| Rôle | Valeur | Usage |
|---|---|---|
| `background` | `#F6F5F1` | fond crème, papier de travail |
| `surface` | `#FFFFFF` | cartes, barres, feuilles |
| `surfaceAlt` | `#FBFAF6` | zones secondaires dans une carte |
| `line` | `#E4E2DA` | filets et bordures |
| `lineSoft` | `#EFEDE6` | séparateurs internes |
| `text` | `#1A1A17` | encre principale |
| `muted` | `#6B6A62` | texte secondaire, labels |
| `primary` | `#1F7A4D` | actions, marque, accents |
| `primaryDeep` | `#145A38` | montants, titres de marque |
| `primaryTint` | `#E3F1E9` | fonds sélectionnés, chips |
| `warning` | `#A14A00` | 21e jour, stock bas |
| `warningTint` | `#FFF1D6` | fonds d'avertissement |
| `danger` | `#B3261E` | retard, erreur, suppression |
| `dangerTint` | `#FBE3E1` | fonds d'erreur |

### Sombre
`background #141412` · `surface #1F1F1C` · `surfaceAlt #262622` ·
`line #33332E` · `text #F1F0EA` · `muted #A8A69C` ·
`primary #3FA871` · `primaryTint #173325` · `warning #F2A65A` ·
`danger #FF8A80`.

### Papier (document, indépendant du thème)
`#FFFFFF` · encre `#1A1A17` · muted `#6B6A62` · filet `#CFCDC3` ·
tint `#E3F1E9`. Un document imprimé reste blanc, même en mode sombre.

Règle : aucun hexadécimal dans un composant ; tout passe par `AppPalette`
ou `ColorScheme`.

---

## 2. Typographie

**Manrope** (variable convertie en 5 graisses statiques : 400/500/600/700/800),
avec licence OFL incluse. Chiffres tabulaires activés globalement
(`FontFeature.tabularFigures`) pour les montants et les prix.

| Rôle | Taille | Graisse | Usage |
|---|---|---|---|
| displaySmall | 32 | 800 | chiffre d'alerte, montant héros |
| headlineLarge | 28 | 800 | salutation, résultat |
| headlineMedium | 23 | 800 | titres d'écran |
| headlineSmall | 20 | 800 | titre de feuille / dialogue |
| titleLarge | 17,5 | 700 | titre d'application, montant |
| titleMedium | 15,5 | 700 | en-tête de carte |
| bodyLarge | 16 | 500 | texte de lecture, champs |
| bodyMedium | 14,5 | 500 | texte courant |
| bodySmall | 13 | 500 | légendes, aides |
| labelLarge | 15 | 700 | boutons |
| labelSmall | 11,5 | 700 + 0,3 | pastilles, sur-titres |

Règles : une seule famille, hiérarchie par taille/poids/espace, pas de
majuscules sur les phrases, les libellés de section en minuscules.

---

## 3. Espacement, rayons, élévation

- Échelle 4/8 : 4, 8, 12, 16, 20, 24, 32, 48.
- Padding de page : 16 sur téléphone, 20 en desktop ; bas de page 116 pour
  laisser respirer le FAB et la barre d'enregistrement.
- Rayons : 12 (champs, petits blocs), 14 (boutons), 18 (cartes),
  24/28 (dialogues/feuilles), 999 (pastilles).
- Cartes : filet 1 px + surface blanche, pas d'ombre en clair ; le papier A4
  garde une ombre portée douce.
- Barre d'enregistrement et FAB : ombre légère uniquement.

---

## 4. Composants

### Boutons
- Primaire `FilledButton` : hauteur 52, rayon 14, vert primaire, texte 700.
- Secondaire `OutlinedButton` : filet 1,5 vert, fond transparent.
- Une seule action primaire par écran ; les actions destructives sont rouges
  et séparées.
- Désactivé : fond `line`, texte `muted`, pas d'action.

### Champs
- Hauteur 54, fond `inputFill`, rayon 12, label au-dessus (13/600),
  aide sous le champ, erreur rouge sous le champ (`errorText` ou
  `InlineError` dans les feuilles).
- Feuilles modales : erreurs inline, jamais de snackbar derrière la feuille.
- Champs numériques : clavier numérique, formatteur de chiffres, suffixe FCFA.

### Cartes
- Surface blanche, filet `line`, rayon 18, padding 14–16.
- En-tête : icône dans un carré teinté 38, titre 16/700, sous-titre muted.
- Cartes cliquables : ripple + sémantique de bouton.

### Pastilles
Stade, fond teinté, texte 11,5/700, icône optionnelle. Tons : primaire,
succès, avertissement, danger, contour. Le texte seul suffit ; la couleur
n'est jamais le seul indicateur.

### Navigation
- < 1024 px : tiroir + hamburger, 300 px ; FAB rond 56.
- ≥ 1024 px : barre latérale fixe 272 px ; FAB étendu « Nouveau document ».
  Un bouton « Navigation » dans la barre du contenu ouvre le même tiroir :
  c'est l'alternative clavier/lecteur d'écran à la barre latérale.
- Élément sélectionné : fond `primaryTint` + barre verticale 3 px
  `primaryDeep` + icône pleine + texte 800. Le tiroir reste la voie
  accessible universelle ; la barre latérale est l'affichage de bureau.
- Le panneau latéral contient l'utilisateur/rôle, la navigation, la note
  hors-ligne et la déconnexion. Sur desktop, la marque et le nom de
  l'entreprise vivent dans l'AppBar ; sur mobile, dans l'en-tête du tiroir.
  Chaque entrée a une sémantique de bouton.

### Feuilles et dialogues
- Feuille : rayon 28 en haut, largeur max 680, poignée, en-tête + fermeture,
  contenu défilant, boutons en bas.
- Le FAB est masqué pendant toute feuille/dialogue (`appModalDepth`).
- Dialogue : icône dans un carré teinté, titre centré, deux actions.

### Document A4
- En-tête marque + coordonnées, filet vert, contrat facultatif, bandeau vert,
  client/dates en deux colonnes, tableau, totaux, retours, signatures,
  pied de page personnalisable.
- Montants en gras, libellés en muted, dates jj/MM/aaaa.
- Le papier reste blanc en thème sombre.

---

## 5. Responsive

| Largeur | Navigation | Grilles | Largeur de page |
|---|---|---|---|
| 320–599 | tiroir | 1 colonne | fluide, padding 16 |
| 600–1023 | tiroir | 1–2 colonnes | fluide |
| ≥ 1024 | barre latérale 272 | 2 colonnes | home/listes 1180, bilans 1060, paramètres 960, formulaires 820 |
| ≥ 1440 | barre latérale | 2 colonnes | mêmes largeurs max |

- `AdaptiveGrid` : téléphone 1 colonne, largeur ≥ 2×370–390 → 2 colonnes.
- Accueil : ≥ 900 px de contenu → deux colonnes (activité à gauche,
  stock à droite) ; sinon une colonne.
- Aucun scroll horizontal ; les tableaux du papier A4 restent dans la page.

---

## 6. Mouvement

- Retours tactiles < 100 ms (ripple/ink).
- Barre de navigation sélectionnée : 180 ms.
- Compteurs du tableau de bord : 550 ms, easeOutCubic, désactivés si
  `MediaQuery.disableAnimations`.
- Barres de stock : 350 ms.
- Pas d'animation décorative en boucle ; une ou deux animations par vue.
- Les animations ne bloquent jamais l'entrée et respectent le mouvement réduit.

---

## 7. Données et hiérarchie

- Chiffres tabulaires partout ; montants alignés à droite.
- Alertes : **calmes à zéro** (surface + icône teintée + check), **fortes**
  quand le compteur est > 0 (fond rouge/ambre plein, texte blanc).
- Le montant « À récupérer » est le chiffre héros de l'accueil.
- Les barres de stock sont directes, sans axe ni légende superflue ;
  les valeurs chiffrées restent visibles.
- Bilans : facturé/reçu/reste en cartes, détail par matériel avec barres,
  listes par date lisibles comme un tableau ; pas de camembert.

---

## 8. Accessibilité

- Cibles tactiles ≥ 48 dp ; espacement ≥ 8 dp.
- Contraste : texte normal ≥ 4,5:1 ; grands titres ≥ 3:1 ; les états ne
  reposent jamais sur la couleur seule (icône + texte).
- Sémantique de bouton + label sur les cartes cliquables, segments, tuiles
  de choix et entrées de navigation ; `container: true` pour les tuiles
  autonomes.
- Champs avec label visible, aide persistante, erreur sous le champ.
- Feuilles : fermeture visible, erreurs inline, focus non masqué.
- Mode sombre testé séparément ; scrim plus sombre, texte ≥ 4,5:1.
- Mouvement réduit respecté.

---

## 9. Anti-patterns

- Pas d'emoji comme icône structurelle ; Material Icons uniquement.
- Pas de seconde famille de police, pas de Playfair/Inter hors marque.
- Pas de dégradé violet/rose, pas de verre dépoli décoratif.
- Pas de snackbar pour une erreur de champ dans une feuille.
- Pas de FAB visible au-dessus d'une feuille ou d'un dialogue.
- Pas d'alerte rouge pleine quand il n'y a aucune alerte.
- Pas de tableau qui déborde horizontalement sur téléphone.
- Pas de texte < 11 px dans le papier A4.

---

## 10. Références visuelles

- `screens/100_home_empty_phone.png` — accueil vide, mobile.
- `screens/104_home_data_desktop.png` — tableau de bord 2 colonnes.
- `screens/103_materials_grid_desktop.png` — grille matériaux.
- `screens/105_home_data_phone.png` — accueil avec données, mobile.
- `screens/21_document_detail.png` — papier A4.
- `screens/53_home_dark.png` — thème sombre.
