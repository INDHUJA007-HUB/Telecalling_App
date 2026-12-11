# Installing MY CONNECT (Android Tester Guide)

Version: `1.0.0+2` (`com.myconnect.myconnect`)

## 1. Download & Allow Installation

1. Open the shared APK download link on your Android phone (via Chrome or your team's Firebase App Distribution invite).
2. When prompted **"For your security, your phone isn't allowed to install unknown apps from this source"**:
   - Tap **Settings**.
   - Toggle **Allow from this source** ON for Chrome (or your File Manager).
   - `[Screenshot placeholder: Allow unknown apps toggle]`
3. Tap **Install** and wait for installation to finish.
   - `[Screenshot placeholder: Android package installer confirmation]`

## 2. Sign In & Enable Notifications

1. Open **MY CONNECT** and sign in with your employee ID / email and password (or activate your account with your one-time activation code).
2. When **Enable Notifications** appears after sign-in, tap **Allow notifications** so you receive incoming call alerts, assigned leads, and due follow-up reminders.
   - `[Screenshot placeholder: Enable Notifications screen]`

## 3. Autostart & Battery Optimization Settings (Vivo, Oppo, Xiaomi, Samsung)

Aggressive OEM battery and background managers can stop **MY CONNECT** from receiving high-priority FCM call alerts when the app is closed. Configure all applicable steps below (and open **Profile -> Push delivery troubleshooting** in the app if alerts do not arrive):

- **Vivo / iQOO (FuntouchOS / OriginOS):**
  1. *Settings -> Apps -> MY CONNECT -> Permissions -> Autostart* -> **ON** (also check *iManager -> App manager -> Autostart*).
  2. *Settings -> Battery -> Background power consumption management -> MY CONNECT* -> **Allow high background power usage**.
  3. *Settings -> Notifications -> MY CONNECT -> Calls & Follow-ups (`myconnect_calls`)* -> **Allow notifications + Pop-up on screen**.
- **Oppo / Realme / OnePlus (ColorOS):**
  1. *Settings -> Apps -> App management -> MY CONNECT -> Battery usage* -> enable **Allow background activity** and **Allow auto-launch**.
  2. Open Android Recent Apps -> tap the menu (`⋮`) on **MY CONNECT** -> tap **Lock**.
  3. *Settings -> Notifications & status bar -> MY CONNECT -> Calls & Follow-ups* -> **Allow**.
- **Xiaomi / Redmi / POCO (MIUI / HyperOS):**
  1. *Settings -> Apps -> Manage apps -> MY CONNECT -> Autostart* -> **ON**.
  2. *Settings -> Apps -> Manage apps -> MY CONNECT -> Battery saver* -> **No restrictions**.
  3. *Settings -> Apps -> Manage apps -> MY CONNECT -> Other permissions* -> enable **Show on Lock screen** and **Display pop-up windows while running in the background**.
- **Samsung (One UI):**
  - *Settings -> Apps -> MY CONNECT -> Battery* -> **Unrestricted**.
  - *Settings -> Notifications -> App notifications -> MY CONNECT* -> verify **Calls & Follow-ups** is ON.

## 4. Support & Feedback

- Report issues or crashes (with your device model, Android version, and approximate time) to your team lead or engineering contact: `<team-contact@example.com>`.
