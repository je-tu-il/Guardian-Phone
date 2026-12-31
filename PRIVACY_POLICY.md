# Privacy Policy — OffGrid

**Effective Date:** December 31, 2026  
**Bundle Identifier:** `com.jetuil.offgrid`  
**Publisher:** JeTuIl (Independent iOS Developer)

## 1. Overview
OffGrid is a mindful screen-time and sleep-balance companion for iPhone and iPad. We do not require accounts, do not run third-party analytics or ad SDKs, and never sell or monetize user data.

## 2. Apple HealthKit Data (App Store Guideline 5.1.3 Compliance)
If you optionally grant read-only access to Apple Health Sleep Analysis (`HKCategoryType.sleepAnalysis`):
- OffGrid reads your recent sleep intervals **strictly on-device** to display your last night's sleep duration and your **Sleep vs. Screen Time Insight**.
- **HealthKit data is NEVER uploaded to any server.**
- **HealthKit data is NEVER shared with accountability partners, advertisers, data brokers, or any third party.**
- **HealthKit data is NEVER used for advertising, marketing, or data mining.**
- You can revoke HealthKit access at any time in iOS Settings → Health → Data Access & Devices → OffGrid, or enter sleep hours manually without enabling HealthKit.

## 3. Local Storage
Your daily screen-time budget, tracked sessions, bonuses, and preferences are stored locally on your device using `UserDefaults`.

## 4. Optional Accountability Partner Sync
If you choose to link with a friend (via private link) or an anonymous accountability partner:
- Communication is end-to-end encrypted (`AES-GCM` with `Curve25519` key agreement).
- Messages contain **strictly structured numeric data** (minutes used, daily limit, and +15-minute request/grant signals).
- **Zero free-form text, zero usernames, zero profile photos, zero location data, and zero HealthKit data** can ever be transmitted.
- You can disconnect from a partner at any time with one tap ("Changer de partenaire").

## 5. In-App Purchases (StoreKit 2)
Optional **OffGrid Pro** subscriptions (`com.jetuil.offgrid.pro.monthly` and `com.jetuil.offgrid.pro.yearly`) are processed exclusively by Apple via StoreKit 2.

## 6. Privacy Manifest (`PrivacyInfo.xcprivacy`)
- `NSPrivacyTracking`: `false`
- `NSPrivacyTrackingDomains`: none
- `NSPrivacyCollectedDataTypes`: none
- `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` — app-local state only)

## 7. Contact
For privacy questions or support, contact support@jetuil.app.
