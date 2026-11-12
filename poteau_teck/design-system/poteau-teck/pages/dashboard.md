# Dashboard — règles spécifiques

S'applique en complément de `MASTER.md`.

- **Une seule zone héros** : la salutation + le montant « À récupérer ».
  Le solde est le premier chiffre lu après le nom.
- **Alertes calmes à zéro** : carte surface, icône teintée, coche verte,
  chiffre 0 en encre. Dès qu'un compteur est > 0, la carte devient pleine
  (rouge pour les retards, ambre pour le 21e jour) et le chiffre passe en blanc.
- **Deux colonnes dès 900 px de contenu** :
  - gauche : première location, alertes, locations en cours/retours du jour,
    à récupérer ;
  - droite : stock disponible, matériaux suivis, barres de stock.
- **Mobile** : même ordre en une colonne ; le stock reste la dernière section
  avant le padding du FAB.
- **Onboarding** : carte unique max 720 px, deux actions maximum
  (ajouter les matériels en primaire, créer une location en secondaire).
- Les compteurs s'animent une seule fois à l'arrivée
  (550 ms, easeOutCubic), sans boucle.
- Le bouton « Nouveau document » est le seul CTA flottant ; sur desktop,
  il est étendu, sur mobile il est rond.
- Ne pas afficher la carte stock quand la base est complètement vide :
  l'onboarding porte l'action.
