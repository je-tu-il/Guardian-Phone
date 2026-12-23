# OffGrid

Une limite de temps par jour pour tes applis. Le soleil descend quand tu les utilises. Quand il fait nuit, OffGrid s'affiche à leur place.

- **Temps réel** : deux automatisations Raccourcis (« est ouverte », « est fermée ») mesurent tes applis. Rien n'est affiché sans mesure.
- **Arrêt** : limite atteinte, OffGrid passe devant l'appli que tu ouvres (iOS 26). Avant iOS 26, tu reçois une notification.
- **Sommeil** : lu dans Santé, ou noté par les raccourcis « Je me couche » et « Je me lève ».
- **Partenaire** : 15 minutes de plus demandent un code que seul son téléphone peut calculer. Aucun serveur.

Limites, blocage natif d'Apple et suite : [docs/APPLE.md](docs/APPLE.md).

L'app se compile sur GitHub (Xcode 26). `ios/OffGrid/Core.swift` contient les calculs, testés dans `ios/OffGridTests`.
