# NeoWe endpoint discovery (31 Dec 2026, public sources only)

Method: downloaded public my.te.eg portal shell + JS bundles
(`my.te.eg/echannel/static/js/main.a344fd4217a63e4e711c.js`, 3.1 MB, and
`1663.*.js`, 11.1 MB) and grepped endpoint path strings. Paths are plain
in the bundle; payload keys are obfuscated by a string decoder, so
payloads use session field names seen in plain bundle calls
(`acctId`, `subscriberId`, `msisdn`, `serviceNumber`, `numberServiceType`,
e.g. `querySubStatusDetailEcare({serviceNumber, numberServiceType})` and
`queryBalance({acctId})`) plus the verified we-quota-monitor protocol.
Base: `https://api-my.te.eg/echannel/service/besapp/base/rest/busiservice`.
No credentials used, no login attempted, no captcha bypass, no app
binary inspected. billing.te.eg did not respond to a plain fetch
(curl 000) — landline billing UI is built natively and falls back to the
official page.

## Implemented natively (untested without real login)
| Service | Endpoint(s) in public bundle |
|---|---|
| Login internet/landline/mobile | `v1/auth/userAuthenticate` (+captcha.te.eg) |
| Usage history | `v1/analysis/queryDailyUsage`, `v1/analysis/queryUsageStatistics`, `cz/v1/resource/getBillingUsage` |
| Invoices/dues | `/cbs/ar/queryCustomerInvoice`, `cz/v1/pay/queryFvDueInfo`, `cbs/bb/queryUnbilledAmount`, `/cbs/ar/queryInvoiceDetail` |
| Payment/recharge logs | `/cbs/ar/queryPaymentLog`, `/cbs/ar/queryRechargeLogCz`, `cbs/ar/queryTransferLog` |
| WE Bonus points | `/cz/v1/auth/getLoyaltyPoints` (+`getLoyaltyToken`) |
| Associated lines | `/cz/v1/account/getAssociatedLines`, `/v1/account/getAssociatedLines`, `/v1/account/switchAccount` |
| Early renew | `cbs/bc/earlyRenew` (convergent: `cz/cbs/bc/earlyRenewForConvergentFv`) |
| Change plan | `cz/v1/offering/queryChangePlanList` → `cz/v1/business/orderCommitForChangeMainOffering` |
| Buy add-on | `v1/offering/queryChangeSupplementaryOfferings` → `cz/v1/business/orderCommitForSupplementaryOffer` |
| Recharge by card/voucher | `cbs/ar/topUpByVoucher`, `/cbs/ar/rechargeByCard` |
| Pay for others | `/cz/v1/custom/validateServiceNumberPay4Others`, `/cz/v1/custom/getEligibleOffersPay4Others`, `/cz/v1/custom/subscribeOfferForOthers` |
| Promise to pay | `/cz/v1/custom/isPromiseToPayEnabled`, `/cz/v1/custom/promiseToPay` |
| Stores/appointments/ticket | `cz/v1/store/queryWeStores`, `cz/v1/reserveyourturn/getCities|getBranches|getServices|getCustomerAppointments|takeAppointment|CreateIssueTicket` |
| News/promotions | `/cz/v1/newfromwe/getNewFromWeList`, `/cz/v1/promotion/queryPromotions` |
| Forgot/register OTP | `/cz/v1/auth/forgetPassword`, `/cz/v1/auth/getSmsVerificationCode`, `/cz/v1/business/registerCz` (official page flow in-app) |
| Social login | `/v1/social/querySocialAccountAuthorizeUrl` (official page flow in-app) |
| Biometric | `v1/auth/userAuthenticateForBiometrics` exists; NeoWe gates remembered login with Face ID locally |

## Also in bundle, not wired yet (next batch candidates)
Auto-recharge (`cz/v1/business/queryAutoRechargeInfo|activateAutoRecharge|modifyAutoRecharge`),
saved cards/auto-pay (`/cz/v1/pay/getCustomerTokens|hasBoundCard|paymentWithSavedCard|paymentWithApplePay|queryDefaultCardForAutoPaymentEcare`),
balance transfer (`cbs/ar/transferBalance`), Salefny (`cz/v1/order/subscribeToSalfnyOffer`),
family sharing (`cz/cbs/bb/queryFamilyUsage|queryFamilyShared`), OTT (`cz/v1/resource/getOttList|changeOtt`),
eSIM (`cz/v1/esim/queryESimDetail`), consumption limit (`cz/v1/consumptionlimit/changeConsumptionLimit`),
suspend/resume (`/cz/v1/subs/suspendResumeService`), messages/notices (`/v1/message/queryMessages`, `/v1/notice/queryNoticeList`),
orders (`/v1/order/getCustOrders`), CDR (`cbs/bb/queryCdr`).

## No public endpoint found
WE Pay wallet transactions, Bonus redemption at partners, parental
controls, push notifications (needs WE push server), router Wi-Fi
control (local router UI only). Native interfaces + official channels
are provided for these instead of dead links.
