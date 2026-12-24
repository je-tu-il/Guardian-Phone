# Ce qu'Apple permet

| Fonction | Installée par AltStore ou SideStore | Avec compte développeur payant |
|---|---|---|
| Mesurer le temps des applis choisies | Oui, avec une automatisation | Oui, sans rien créer |
| Choisir les applis dans OffGrid | Non, dans l'automatisation | Oui |
| Afficher OffGrid à l'ouverture d'une appli | Oui, iOS 26 | Oui |
| Rendre l'appli impossible à ouvrir | Non | Oui, avec Family Controls |
| Lire le sommeil dans Santé | Non | Oui |

## Pourquoi un lien ne peut pas tout installer

Un lien iCloud installe un **raccourci**. L'**automatisation**, qui le lance à l'ouverture d'une appli, reste propre à chaque iPhone : Apple ne documente aucun moyen de la partager ou de la créer depuis une app.
OffGrid fait donc mieux qu'un lien pour le raccourci : « Compter mon temps » est fourni par l'app et déjà présent dans Raccourcis. Il reste une seule automatisation à créer, au lieu de deux.

## Pourquoi Santé bloque

L'app demande le droit HealthKit, mais l'outil d'installation signe l'app à nouveau avec sa propre liste de droits. Celle de SideStore ([ALTCapabilities.m](https://github.com/SideStore/AltSign/blob/master/AltSign/Capabilities/ALTCapabilities.m)) ne contient pas HealthKit. Ce n'est ni un réglage de l'iPhone, ni un bug de lecture.
En attendant, OffGrid propose de noter sa nuit à la main. Avec le compte payant, la lecture déjà écrite fonctionnera sans changement.

## Le partenaire

- Le lien d'invitation contient un secret. Les deux téléphones s'en servent pour chiffrer leurs messages.
- Les messages passent par ntfy.sh, un relais public gratuit, qui ne voit que du texte chiffré et l'efface après 12 heures. Pour un vrai lancement, héberger son propre serveur ntfy et changer `Relay.server`.
- Avec un inconnu : ni nom, ni message libre. Seulement le temps d'écran, la demande et l'accord.
- Sans notification à distance, une demande arrive quand le partenaire ouvre OffGrid ou une appli suivie. Le compte payant permettra une vraie notification immédiate.

## Pour activer le blocage natif

1. Prendre le compte développeur Apple.
2. Dans Xcode, ajouter la capacité Family Controls.
3. Pour TestFlight ou l'App Store, envoyer le [formulaire d'Apple](https://developer.apple.com/contact/request/family-controls-distribution).
4. Ajouter une extension Device Activity : elle bloquera à la seconde où la limite tombe.

## Limites

- Une automatisation peut être désactivée par l'utilisateur.
- Si un signal se perd, le compte peut s'inverser. Ouvrir OffGrid remet tout d'aplomb, et une session de plus de 3 heures est ignorée.
