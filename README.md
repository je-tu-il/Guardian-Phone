# OffGrid

Une limite de temps par jour pour tes applis. Le soleil descend quand tu les utilises. Quand il fait nuit, OffGrid s'affiche à leur place.

- **Temps réel** : une seule automatisation Raccourcis, avec l'action « Compter mon temps » déjà fournie par l'app.
- **Arrêt** : limite atteinte, OffGrid passe devant l'appli que tu ouvres (iOS 26). Avant iOS 26, tu reçois une notification.
- **Sommeil** : lu dans Santé quand l'installation le permet, sinon noté à la main.
- **Partenaire** : quelqu'un que tu connais (lien d'invitation) ou un inconnu. Vos téléphones se synchronisent, messages chiffrés.

Limites, blocage natif d'Apple et suite : [docs/APPLE.md](docs/APPLE.md).

L'app se compile sur GitHub (Xcode 26). `ios/OffGrid/Core.swift` contient les calculs, testés dans `ios/OffGridTests`.
