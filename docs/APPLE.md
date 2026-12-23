# Ce qu'Apple permet

| Fonction | Sans compte payant | Avec compte développeur payant |
|---|---|---|
| Mesurer le temps des applis choisies | Oui, par Raccourcis | Oui |
| Afficher OffGrid à l'ouverture d'une appli | Oui, iOS 26 | Oui |
| Rendre l'appli impossible à ouvrir | Non | Oui, avec l'autorisation Family Controls |
| Lire le sommeil dans Santé | À vérifier : l'installation doit garder le droit HealthKit, un IPA non signé ne l'a pas | Oui |
| Publier sur l'App Store | Non | Oui, après accord d'Apple sur Family Controls |

Le blocage natif est déjà écrit (`Store.applyShield`). Il reste inactif tant qu'Apple refuse l'autorisation, et l'app le dit.

## Pour l'activer

1. Prendre le compte développeur Apple.
2. Dans Xcode, ajouter la capacité Family Controls (elle complète `ios/OffGrid.entitlements`).
3. Pour TestFlight ou l'App Store, envoyer le [formulaire d'Apple](https://developer.apple.com/contact/request/family-controls-distribution). Des développeurs signalent plusieurs semaines d'attente.
4. Ajouter une extension Device Activity : elle bloquera à la seconde où la limite tombe, même sans ouvrir OffGrid.

## Limites de la version actuelle

- Les automatisations peuvent être désactivées par l'utilisateur.
- Verrouiller l'iPhone sans quitter l'appli peut ne pas compter comme une fermeture. Une session de plus de 3 heures est ignorée.
- Si la limite tombe pendant l'utilisation, une notification prévient. La page d'arrêt vient à l'ouverture suivante.
- Le code du partenaire freine l'envie du moment, ce n'est pas un coffre-fort. Un suivi en direct demanderait CloudKit ou un serveur.

Sources : [mode de lancement des actions](https://developer.apple.com/documentation/appintents/appintent/supportedmodes), [compte gratuit et Family Controls](https://developer.apple.com/forums/thread/803362).
