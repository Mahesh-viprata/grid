# Vision

`HostelGrid` exists so that a PG or hostel owner can run beds, admissions, rent and incidents from a phone, without a paper register or a spreadsheet.
It serves the owner, who has three to five hostels, and the wardens who run each one.
It turns a walk-in, a payment, a notice or a complaint into a record that is tied to a bed and a resident.
It owns exactly one thing: the owner's operational record of who is in which bed and what they owe.

## The bed is the unit

The bed matrix is the centre: floors, rooms and beds, each bed showing its live state.
A bed changes state only through a guided flow; a status chip never writes a status by itself.
There is no direct override, even to fix a wrong tap, because one direct write breaks the dues and deposit record.
A vacant bed becomes occupied only through the admission form.
An occupied bed becomes vacant only through the vacate flow, and the settlement sheet opens before the bed is freed.
An advance hold blocks a second booking of the same bed.
A vacating bed can be reserved for the next resident while the current resident stays.
The setup wizard requires at least one floor, one room and one sharing type before the dashboard opens.

## Money follows the real stay

Rent cycles are anchored to the day the resident joined, not to the calendar month.
Fortnightly, monthly, lump-sum and day-wise stays are all billed as agreed, with part payments and owner discounts.
A promise to pay silences reminders until the promised date, then puts the resident at the top of the dues list.
The owner sets the house rules, the fines, the notice period and the deposit; a default is a suggestion the owner can edit.
Residents pay by cash or to the warden's UPI only; the app records the payment and never moves the money.
The owner can view the income of each month; a tax invoice is not built until the Captain decides it.

## The owner sends, the app prepares

A WhatsApp message is one tap: the app fills the text, and the owner reads it and presses Send.
The app does not send a message by itself today; automated sending through the WhatsApp API is a later decision for the Captain.
The owner edits the message templates, and an empty optional value, such as the UPI ID, never breaks a message.
Residents have no app and no login, and admission takes no Aadhaar number and no ID photo; both are planned later, not built now.

## Say only what is true

In-app text, store text, the website, the Privacy Policy and the Terms describe the app that is shipped today.
Today the records live in a private database on the device, and nothing is uploaded to HostelGrid servers or to a cloud drive.
The only network calls today are the address lookup at setup and opening a WhatsApp link.
A claim about hosting, encryption, retention or compliance is written only after it is true in the deployed system.
Invented testimonials, unverified badges and pricing for plans that do not exist are removed, not softened.
The owner can delete one resident, one due, or all local data, and can lock the app with a PIN.
Google Sheets is not part of the product, and a document that still describes it is corrected to the real direction.

## Local now, backend next

The app uses local SQLite today so that it can reach the Play Store fast.
The planned backend is Python FastAPI with PostgreSQL and a React web frontend.
When it ships, the device store becomes a cache, and each item of `docs/backend-golive-checklist.md` is done first.
The HostelGrid team registers each hostel first, then groups the hostels under the owner's id; owners do not sign up by themselves.
An owner sees all of their hostels; one hostel is never assumed.
A warden may log in on two or three devices only; this is planned with the backend, not before it.
The hard-coded review login ends when backend authentication replaces it.
Paid plans are undecided; no recurring cost and no price is added without the Captain's decision in `docs/costs.md`.

## One rule, one place

A rule that many screens share is written once and reused, as the phone rule is in `Validators.validatePhone`.
Every Captain decision gets a numbered entry in `docs/decisions.md`.
A change passes `flutter analyze` and `flutter test`, and a behaviour change comes with a test.
A Maestro flow that resets app data runs on a test device only, never on the Captain's phone.

## Scope

It is not a resident app, not a payment gateway, and not a smart-lock or electricity-meter system.
It is not a vacancy listing: it does not show beds to the public or find residents for the owner.

A change aligns when it ties a real event to a bed and a resident, bills the stay as the owner agreed it, leaves the owner to press Send, works for an owner with several hostels, and keeps every word on screen and in the policy true of the shipped app.
A change should be resisted when it writes a bed state outside a guided flow, sends a message without the owner, moves money through the app, adds a resident login, an ID capture, a public listing, a price or a recurring cost before the Captain decides it, claims something the deployed system does not do, or sends records off the device before the go-live checklist is done.
