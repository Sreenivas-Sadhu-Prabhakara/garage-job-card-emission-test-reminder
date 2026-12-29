# Garage Job Card & Emission-Test Reminder

A digital job card for a two-wheeler or car repair garage. Record the odometer, the
complaints, the work done, and the parts and labour; keep a **service history per
registration number**; and get reminded about the **next service** and the **PUC certificate**
(India) or **registration renewal** (Philippines) — so the repeat visit and the lapsed
certificate don't walk out of the door.

Everything stays on the device. There is no account, no server and no network call.

Explainer site: **[docs/index.html](docs/index.html)** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/).

## What it does

- **A job card per visit.** Odometer, complaints, work done, and parts/labour lines, each
  priced in whole paise or centavos. The total is the exact sum of the lines.
- **A service history per vehicle,** keyed on the registration number. The plate is matched
  ignoring case, spaces and punctuation, so `KA 01 AB 1234` and `ka01ab1234` are one vehicle,
  not two.
- **Closed cards are fixed records.** A closed card is never edited or deleted. A mistake is
  corrected by a new card that supersedes it; the original stays, visibly marked. Totals are
  always re-summed from the lines — never a stored running total.
- **Reminders you send.** The app writes a polite message and builds a `wa.me` / `sms:` link.
  You send it from your own WhatsApp or SMS and mark it sent. The app sends nothing and shows
  as sent only what you confirmed.
- **No false "all clear".** A vehicle whose PUC / renewal date you have not entered is listed
  on its own, never counted as fine. Overdue items come first.
- **Offline, private, no account.** One JSON file on the device. No sign-up, no server, no
  analytics, no network calls.

## Who it's for

Small two-wheeler and car repair garages in India and the Philippines that run on paper job
cards today, keep no service history, and never follow up.

## The named rules it implements

The reminder is always driven by the **date you enter** (the PUC expiry, the registration-
renewal date, or the last service). The statutory periods below are used **only to suggest**
the next PUC expiry, are **editable in Settings**, and are shown as **unverified** in the app
until you confirm them against the current rule. Nothing here is hard-coded as fact.

| Rule | What the app does | Source (and date checked) |
| --- | --- | --- |
| **PUC certificate, CMVR rule 115(7)** (India), as amended by the **Central Motor Vehicles (Sixteenth Amendment) Rules, 2026 — G.S.R. 991(E)** | Suggests the next PUC validity by emission norm (BS-I/II/III = 3 months; BS-IV = 6 months; BS-VI private = 36 / 12 / 6 months and transport = 24 / 12 / 6 months by age ≤6 / ≤10 / over 10 years from first registration), with a 10-day renewal grace. Editable; shown unverified. | [CMVR 1989 (PDF)](https://cgtransport.gov.in/Notification/CMVR_1989.pdf) · [G.S.R. 991(E) report](https://www.onmanorama.com/news/india/2026/11/19/puc-certificate-validity-extended-to-3-years-for-newer-bs-vi-private-vehicles.html) · via Open MSME law_check, verified 22 Dec 2026 |
| **Vehicle registration renewal / emission test** (Philippines) | Reminds on the registration-renewal date you enter, and says "emission test (PETC) or PMVIC inspection". Does **not** call it an "MVIS certificate" and does **not** assume how long a test result is valid. | [LTO clarification (Inquirer)](https://newsinfo.inquirer.net/1504727/lto-clarifies-mandatory-vehicle-inspection-at-pmvics-still-suspended-vehicle-owners-can-choose-to-have-inspection-at-pmvic-or-petc) · [LTMS renewal guide](https://ltmsportals.ph/vehicle-registration-renewal/) · via Open MSME law_check, verified 22 Dec 2026 |

Statutory periods and penalties change (for example, the Jan Vishwas changes to Motor
Vehicles Act penalties). This tool prints no fine amounts, and the PUC periods are parameters
you confirm — check the current rule before you rely on a date.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # every job-card, money, date and reminder rule
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

The app asks for no permissions. It makes no network calls, so the released Android app needs
no internet permission.

## How the code is laid out

```
lib/
  domain/   pure Dart: every rule, no Flutter imports, unit-tested
  data/     local persistence (shared_preferences) and the store
  ui/       screens and widgets
test/       table-driven unit tests per rule + a widget test of every screen
docs/       the explainer site published with GitHub Pages
```

`lib/domain/` holds all the business logic and imports no Flutter, no storage and no plugins,
so it runs and is tested without a device — a test enforces this.

| File | What it owns |
| --- | --- |
| `domain/money.dart` | Integer minor-unit amounts, Indian vs western grouping, and a parser that checks typed commas instead of stripping them |
| `domain/dates.dart` | A calendar `Day`, month/year arithmetic with end-of-month clamping, day differences |
| `domain/registration.dart` | Normalising a plate so one vehicle is one history |
| `domain/puc.dart` | The editable PUC validity rule set and the suggestion engine |
| `domain/jobcard.dart` | Job cards, line items, derived totals, closed vs open |
| `domain/garage.dart` | The whole book: settings, vehicles, cards, reminders, and the derived queries |
| `domain/reminder.dart` | Due status, the reminder message, and the `wa.me` / `sms:` links |
| `domain/export.dart` | CSV of the cards and a readable summary |

Amounts are integer **minor units** (paise, centavos) everywhere, never floating point. Rounding
never happens in arithmetic; a total is the exact sum of the lines.

## Dependencies, and why each one is here

| Dependency | Why |
| --- | --- |
| `flutter` | The SDK. |
| `shared_preferences` | The smallest well-known local store that works on both platforms. The book is a few hundred lines of JSON; a database engine would be more moving parts for no gain. |
| `flutter_lints` | Lint rules, development only. |

No state-management, HTTP, date, i18n, analytics or crash-reporting package. Reminder links and
exports are built with the Dart standard library; the message is copied to the clipboard or
opened with a link the user taps.

## Scope and accuracy — what it does NOT do

- **No cloud, no account, no sync.** The book lives on one device, and there is **no automatic
  backup** — export it yourself. It cannot be opened on a second device, and two people cannot
  keep it at once.
- **Not an accounting, GST/VAT or tax-filing tool.** The job-card total is parts plus labour,
  before any tax the garage adds under the current rules.
- **Not a compliance verdict.** It reminds you of dates you entered. It never says a vehicle is
  road-legal, compliant or certified. The PUC validity figures are a suggestion to confirm
  against the issued certificate, shown unverified until you tick that you have checked them.
- **Philippines: registration-renewal date only.** It does not track an emission-test or
  inspection certificate and does not assume how long a test result is valid.
- **It never sends a message.** It writes the text and builds the link; you send it from your
  own WhatsApp or SMS. It has no messaging permission.
- **English-only interface.**

Who can read the local data file: anyone with access to this device and the installed app.
Registration numbers and owner details stay on the device and never appear in any network
request or export filename.

MIT licensed. Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/).
