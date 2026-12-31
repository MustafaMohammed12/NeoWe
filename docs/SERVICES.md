# MyWE service parity inventory (31 Dec 2026)

Sources: App Store My WE https://apps.apple.com/eg/app/my-we/id1413151505 ·
te.eg My WE App https://te.eg/en/w/my-we-app · WE Space
https://www.te.eg/en/personal/home/we-internet/we-space/ · WE Bonus
https://te.eg/en/w/we-bonus-service · WE Pay https://te.eg/en/personal/we-pay ·
fixed voice FAQ https://www.te.eg/about-te/faq/fixed-voice · broadband FAQ
https://www.te.eg/en/about-te/faq/fixed-broadband · open-source protocol
https://github.com/asstt765/we-quota-monitor

| MyWE service | NeoWe | Route |
|---|---|---|
| Home usage/remaining/renewal/balance/speed | Native | api-my.te.eg offerings+freeUnit+balance |
| Add-on bundles owned | Native display | freeUnit |
| Early renew / change plan / buy add-on / gaming / Salefny | Native | portal endpoints (ENDPOINTS.md), confirm first |
| Recharge voucher / pay for others / transfer / auto-recharge / saved cards | Native | portal endpoints; Apple Pay/new card official portal |
| WE Space catalogue | Native | change-plan endpoint list for the line (real WE prices) |
| Usage forecast + VAT recharge calculator | Native | computed from snapshot |
| Offers/news | Native list | te.eg promotions |
| WE Bonus points | Native | getLoyaltyPoints; deals official te.eg page |
| WE Pay wallet | Services tab | official te.eg page / *7# / 565 |
| Mobile lines (Control/Nitro/Gold, codes) | Codes native, plans official page | USSD from WE SIM; no mobile login in NeoWe |
| WE Air | Services tab | official te.eg page |
| Landline plans/add-ons | Services tab | official FAQ/portal |
| Fault report / request / complaint / chat | Support + Services | 19777/111/chat/portal |
| Stores | Support link | te.eg |
| Associated lines / family / OTT / eSIM / messages / orders / CDR | Native | portal endpoints (ENDPOINTS.md) |
| Router/Wi-Fi management | Native guide | router page 192.168.1.1; no router login stored |
| Notifications | Local quota alert | no push server (privacy) |
| Account/profile/delete account | Account tab + official delete page | |
| Usage history (daily/monthly) | Native | queryDailyUsage/queryUsageStatistics/getBillingUsage |
| Bonus partner redemption, parental controls, WE Pay wallet txns | Official channels | no public endpoint; native info + official page, no fake success |

Privacy unchanged: session memory-only, Keychain only if remember-me,
official web views use a non-persistent data store, no tracking/server.

## Login account types (official MyWE)
- Home internet: service number = landline with governorate code + password.
  NeoWe native (captcha.te.eg -> api-my.te.eg userAuthenticate).
- Landline: service number = landline with governorate code. NeoWe native login attempt on same portal endpoint; official
  https://billing.te.eg/ar-EG/Login fallback in-app.
- Mobile: service number = WE mobile number. NeoWe native login attempt (acctId = mobile number,
  isMobile=Y) on same portal endpoint; official https://my.te.eg/
  fallback in-app. Untested without real login.
- Create account / forgot password: SMS OTP to contract mobile, official
  https://my.te.eg/user/signup and /user/reset-password in-app.
  Social login (Facebook/Google/Huawei/Apple) on official portal.
- Biometric: Face ID/Touch ID gate for remembered home-internet login
  (Keychain only if remember-me enabled).

See docs/ENDPOINTS.md for the public-bundle endpoint inventory.
