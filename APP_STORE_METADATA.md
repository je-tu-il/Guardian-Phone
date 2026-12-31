# App Store Metadata — OffGrid

- **Bundle ID:** `com.jetuil.offgrid`
- **Version:** `1.1.0` (Build `2`)
- **Primary Category:** Health & Fitness (Secondary: Productivity)
- **Age Rating:** 4+
- **Price:** Free with optional Auto-Renewable Subscriptions (**OffGrid Pro**)

---

## StoreKit 2 Product IDs

| Product ID | Type | Price (EUR) | Reference Name |
|---|---|---|---|
| `com.jetuil.offgrid.pro.monthly` | Auto-Renewable Subscription (1 Month) | €2.99 / mo | OffGrid Pro — Monthly |
| `com.jetuil.offgrid.pro.yearly` | Auto-Renewable Subscription (1 Year) | €19.99 / yr | OffGrid Pro — Yearly |

---

## French Listing (FR)

**Nom (30 car. max):** `OffGrid : Écran & Sommeil`  
**Sous-titre (30 car. max):** `Limite douce & partenaire`  
**Texte promotionnel (170 car. max):**  
Un ciel qui passe du jour à la nuit au fil de votre temps d'écran, un bilan Sommeil vs Écran privé sur l'appareil, et un partenaire d'engagement chiffré sans messagerie.

**Description (FR):**  
Reprenez la main sur votre attention sans culpabilité. **OffGrid** transforme votre budget d'écran quotidien en un ciel vivant : le soleil descend à mesure que vos minutes s'écoulent, jusqu'à la tombée de la nuit.

**Ce qui rend OffGrid unique :**
- **Suivi par Raccourcis Apple** : une seule automatisation locale compte votre temps réel sur les applications que vous choisissez, puis affiche un écran de pause calme lorsque votre limite est atteinte.
- **Équilibre Sommeil & Temps d'écran** : connectez Apple Santé en lecture seule (ou notez votre nuit à la main) pour visualiser le lien entre votre repos et votre temps d'écran. Vos données Santé restent 100 % sur votre iPhone.
- **Partenaire d'engagement chiffré** : invitez un proche par lien privé ou reliez-vous anonymement à une autre personne qui souhaite décrocher. Aucun chat, aucun nom, aucune photo : seuls vos compteurs de temps et les demandes de +15 min circulent, chiffrés de bout en bout.
- **Respect total de la vie privée** : zéro compte, zéro publicité, zéro pistage.

**OffGrid Pro (optionnel) :**  
Soutenez le projet et débloquez les analyses complètes Sommeil vs Temps d'écran et les pactes partenaires illimités (2,99 €/mois ou 19,99 €/an).

**Mots-clés (100 car. max):**  
`temps ecran,detox digitale,sommeil,focus,bien etre,raccourcis,partenaire,limite apps,deconnexion`

---

## English Listing (EN)

**Name (30 chars max):** `OffGrid: Mindful Screen & Sleep`  
**Subtitle (30 chars max):** `Calm Limits & Sleep Balance`  
**Promotional Text (170 chars max):**  
Watch the sky shift from daylight to night as you use your daily app budget, compare sleep vs. screen time privately on-device, and stay accountable with a partner.

**Description (EN):**  
Build healthier phone habits without harsh lockouts. **OffGrid** turns your daily screen-time budget into a calm living sky—the sun sets as your chosen apps consume your budget, signaling when it is time to unplug.

**Key Features:**
- **Apple Shortcuts Automation Tracking**: One quick local automation tracks the apps you choose and gently brings up a pause screen when your daily budget runs out.
- **Sleep vs. Screen Time Insight**: Optionally read your sleep duration from Apple Health (or log it manually) to see how your rest balances with your daily screen time. Health data never leaves your iPhone.
- **End-to-End Encrypted Accountability Partner**: Pair with a friend via a private invite link or match anonymously with someone else unplugging. Zero chat, zero usernames, zero photos—only encrypted numeric minutes and +15 min requests.
- **Privacy First**: No account required, no ads, no analytics.

**OffGrid Pro (optional):**  
Unlock extended 30-day sleep & screen-time insights and unlimited partner pledges (€2.99/month or €19.99/year).

**Keywords (100 chars max):**  
`screen time,digital detox,sleep tracker,mindful,focus,app limit,accountability,shortcuts,unplug`

---

## App Review Notes (Important for Apple Reviewers)
1. **Apple Shortcuts Automation (Core Tracking Mechanism):**
   - Tap **"Commencer"** on the Home screen (or open **Réglages → Revoir les réglages de Raccourcis**) to see the 3-step Apple Shortcuts setup using OffGrid's native `CountTimeIntent` ("Compter mon temps") `AppIntent`.
   - FamilyControls / ManagedSettings hard-blocking UI is cleanly compiled out (`#if OFFGRID_FAMILY_CONTROLS`) for this release so reviewers never encounter an unentitled or failing Screen Time authorization button.
2. **HealthKit Usage (Guideline 5.1.3):**
   - OffGrid requests optional, read-only access to `HKCategoryType.sleepAnalysis` solely to display last night's sleep duration and compute the on-device **Sleep vs. Screen Time Insight** (visible in Settings and Night views).
   - Sleep data never leaves the device, is never sent over the network, is never shared with partners, and is never used for ads or analytics.
   - If HealthKit is denied or has no data, users can log their night manually via the Night sheet.
3. **Anonymous Partner Matching (Guideline 1.2 / Safety):**
   - The optional partner feature supports ZERO user-generated text, ZERO usernames, ZERO images, and ZERO free-form messaging.
   - The encrypted `Note` payload (`Partner.swift`) strictly serializes an enum (`status | ask | grant`) plus two integers (`used`, `allowed`). It is technically impossible for a stranger to send abusive text, links, or media, and users can unpair instantly with one tap ("Changer de partenaire").
4. **In-App Purchases:**
   - Uses StoreKit 2 (`com.jetuil.offgrid.pro.monthly` and `com.jetuil.offgrid.pro.yearly`) with a visible Restore Purchases button and complete auto-renewal disclosure in Settings.
