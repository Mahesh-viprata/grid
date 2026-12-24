# HostelGrid Features & Notification Engine

HostelGrid gives Indian hostel and PG operators an integrated toolkit for day-to-day operations. By combining in-app proactive alerts with zero-cost, 1-tap WhatsApp messages that you review and send yourself, HostelGrid reduces manual follow-ups, helps recover delayed rent faster, and streamlines property management.

---

## 1. In-App Notification & Operational Alert Engine

The HostelGrid alert engine continuously monitors your property's bed matrix, occupancy logs, and financial transactions, triggering proactive notifications before issues turn into lost revenue.

### 1. Automated Rent Due & Grace Period Engine

- **Schedule & Logic:** Rent cycles trigger automatically on the 1st or custom calendar date. A configurable **3-day grace period** allows residents to clear dues without penalty.
- **Late Fee Engine:** On Day 4 at 00:01 AM, the automated late fee rule triggers, appending a daily fine (default: **₹50/day**) directly to the resident’s outstanding ledger balance.
- **Visual Status:** Beds transition automatically from Emerald (Clear) to Amber (Due) to Crimson (Overdue).

### 2. Promise-to-Pay (PTP) Commitment Alerts

- **Intelligent Noise Suppression:** When a resident requests an extension (e.g., waiting for monthly salary credit on the 7th), staff can record a Promise-to-Pay date with a single tap.
- **Quiet Window:** The system silences aggressive overdue alarms during the agreed window.
- **Expiry Escalation:** On the morning of the committed PTP date, the dashboard alerts the manager. If unpaid by 11:59 PM, high-priority notifications re-engage.

### 3. 15-Day Room Vacating Countdown & Deposit Settlement

- **Advance Checkout Tracker:** When a resident submits their departure notice, the bed is tagged with the orange "Vacating Soon" state, initiating an automatic 15-day countdown.
- **Deposit Clearance Engine:** Calculates security deposit refunds by deducting unpaid rent, utility adjustments, and verified room damage deductions.
- **Bed Re-Listing:** Flags the bed as available for advance booking to prospective walk-in inquiries 15 days before the resident moves out.

### 4. 48-Hour Advance Booking Hold Timer

- **Token Advance Holds:** When a prospect books a bed by paying an advance token fee, the bed locks into an Amber "Advance Token" state.
- **Automatic Expiry:** A 48-hour countdown timer begins. If the prospect fails to complete full check-in and balance payment within 48 hours, the system alerts the manager to either extend the hold or release the bed back to vacant inventory.

### 5. Incident & Maintenance Tracking Alerts

- **Ticket Dispatch:** Resident complaints (Wi-Fi drop, AC servicing, plumbing leak) generate a trackable ticket.
- **Maintenance Tracking:** Unresolved tickets remain tracked on the manager dashboard until marked resolved by staff.

---

## 2. 1-Tap WhatsApp Messages (₹0 SMS API Cost)

### Zero Cost Architecture

Traditional hostel software forces owners to buy expensive third-party SMS bundles or pay ₹0.60–₹1.20 per WhatsApp Business API message.

HostelGrid uses **Direct Native Device Intent Integration**. Tapping "Send Notice" launches WhatsApp directly on the operator's smartphone or desktop with the resident's phone number and the personalized message pre-filled. You review the message and press Send yourself, so delivery is **100% free with zero external API bills**. HostelGrid never sends WhatsApp messages automatically or on your behalf.

### Dynamic Template Variables & Tokens

All templates support dynamic interpolation tokens:

- `{tenant_name}`: Resident's full name (e.g., Rahul Sharma)
- `{room_number}`: Allocated room number (e.g., 302)
- `{bed_label}`: Specific bed identifier (e.g., Bed B-1)
- `{amount}`: Calculated monetary sum formatted in INR (e.g., ₹8,500)
- `{due_date}`: Target deadline date (e.g., 05-Nov-2026)
- `{hostel_name}`: Registered property name (e.g., Sri Sai Luxury Coliving)
- `{upi_id}`: Owner's verified direct payment VPA (e.g., srisaihostel@okhdfcbank)
- `{phone}`: Manager or warden contact phone number (e.g., +91 98765 43210)

---

## 3. WhatsApp Message Templates

These are ready-made templates. You choose when to use one: tap the button, WhatsApp opens with the text pre-filled, and you press Send.

### Template 1: Pre-Due Rent Reminder

> **Suggested use:** About 2 days before the rent cycle deadline.  
> **Purpose:** Friendly advance notice to facilitate timely transfers.

```text
Namaste {tenant_name},

This is a gentle reminder from {hostel_name}. Your monthly accommodation fee of ₹{amount} for Room {room_number} ({bed_label}) is due on {due_date}.

Please complete your payment before the due date to avoid the automatic ₹50/day late fee:
👉 Pay directly via UPI: {upi_id}

Once transferred, please share your payment screenshot here for an instant digital receipt.

Warm regards,
Management - {hostel_name}
Contact: {phone}
```

---

### Template 2: Overdue & Late Fine Notice

> **Suggested use:** The day after the grace period expires (Day 4 of the billing cycle).  
> **Purpose:** Formal notification of payment default and daily late charge activation.

```text
URGENT: Outstanding Dues Notice

Dear {tenant_name},

Your rent of ₹{amount} for Room {room_number} ({bed_label}) at {hostel_name} was due on {due_date} and is now OVERDUE.

As per hostel house rules, the standard 3-day grace period has elapsed. A daily late fee of ₹50/day has been activated on your ledger.

Total Current Outstanding: ₹{amount}
👉 Direct UPI Payment: {upi_id}

Kindly clear the balance immediately today to prevent further late charges or administrative review. If you have already paid, please reply with your UTR/Reference number.

Hostel Administration
{hostel_name} | {phone}
```

---

### Template 3: Instant Payment Receipt with UPI VPA

> **Suggested use:** Right after you confirm a payment in the app.  
> **Purpose:** Digital proof of payment, building resident trust and creating an audit trail.

```text
🧾 PAYMENT RECEIPT - {hostel_name}

Received with thanks from: {tenant_name}
Room / Bed: Room {room_number} - {bed_label}
Amount Received: ₹{amount}
Payment Mode: UPI / Online Transfer ({upi_id})
Date & Time: {due_date}
Remaining Dues Balance: ₹0.00

Thank you for your prompt payment! Your bed status is updated to ACTIVE in our system. You can view your complete payment history at any time with management.

Issued by:
Management - {hostel_name}
Queries: {phone}
```

---

### Template 4: Promise-to-Pay (PTP) Commitment Notice

> **Suggested use:** When a resident requests a rent extension and commits to a specific date.  
> **Purpose:** Formal acknowledgment of agreed extension date and payment terms.

```text
Promise-to-Pay (PTP) Confirmation

Dear {tenant_name},

As per your discussion with management, your request to extend the rent payment of ₹{amount} for Room {room_number} ({bed_label}) has been approved until {due_date}.

Details of Agreement:
- Extended Payment Deadline: {due_date}
- Agreed Settlement Amount: ₹{amount}
- Property: {hostel_name}

Late penalty charges will remain paused until this agreed date. Please ensure the full dues are transferred via UPI ({upi_id}) on or before {due_date}.

Thank you for your cooperation!
Manager, {hostel_name}
{phone}
```

---

### Template 5: 15-Day Vacating Notice & Settlement Statement

> **Suggested use:** After you record a resident's checkout notice.  
> **Purpose:** Confirmation of checkout date and final security deposit balance breakdown.

```text
15-Day Checkout & Security Deposit Settlement Notice

Dear {tenant_name},

We have received your official 15-day notice to vacate Room {room_number} ({bed_label}) at {hostel_name}. Your scheduled move-out date is set for {due_date}.

Deposit Settlement Summary:
1. Room inspection & key handover will be conducted on your final day.
2. Any pending utility bills or room repair costs will be adjusted against your refundable security deposit.
3. The remaining balance of ₹{amount} will be refunded directly to your bank account / UPI within 24 hours of room clearance.

Please coordinate with the warden at {phone} for packing schedule and gate pass clearance.

Wishing you the very best in your next journey!
{hostel_name} Administration
```

---

### Template 6: Resident Onboarding & Bed Allocation Pass

> **Suggested use:** After completing the 60-second walk-in admission.  
> **Purpose:** Official welcome letter, Wi-Fi credentials, and house rules.

```text
🎉 Welcome to {hostel_name}!

Namaste {tenant_name},

We are thrilled to welcome you to our community! Your onboarding is complete and your bed has been successfully allocated.

Allocation Details:
- Room Number: Room {room_number}
- Bed Code: {bed_label}
- Check-in Date: {due_date}
- Advance / Rent Paid: ₹{amount}

Essential Information:
📶 Wi-Fi Network: {hostel_name}_HighSpeed
🔑 Gate Timings: 06:00 AM to 10:30 PM
🍽️ Food Timings: Breakfast (7:30-9:30 AM) | Dinner (7:30-10:00 PM)
📞 Warden Contact: {phone}

Please treat the hostel premises with care and review the hostel house rules displayed on your room notice board. Welcome home!

Management - {hostel_name}
```

---

### Template 7: Disciplinary / House Rules Infraction Notice

> **Suggested use:** After a recorded infraction of hostel policy (noise violations, unauthorized guests, smoking).  
> **Purpose:** Formal documentation of house rule infractions.

```text
Official Advisory: Hostel House Rules Notice

Dear {tenant_name} (Room {room_number}, {bed_label}),

This is an official communication from {hostel_name} management regarding a reported infraction of hostel policies:

Incident Description: Infraction of community living / quiet hours / visitor policy.
Date of Occurrence: {due_date}

At {hostel_name}, we prioritize safety, comfort, and peaceful coexistence for all residents. Continued violation of house rules will attract administrative penalties of ₹{amount} or cancellation of your residency agreement.

Please meet the hostel warden today at {phone} to clarify this matter.

Administration Office
{hostel_name}
```
