# HostelGrid WhatsApp Reminder & Notification Templates Specification

**Version:** 1.0.0  
**Storage Tier:** SharedPreferences (`WhatsAppService`) with fallback defaults  
**Cost Model:** ₹0.00 SaaS Fees (Native Android Intent dispatch)  

---

## 1. Overview

HostelGrid incorporates an on-device WhatsApp notification engine that transforms dynamic resident and financial records into formatted WhatsApp messages with pre-filled UPI payment links.

### Available Dynamic Variable Tokens
| Token | Description | Sample Resolved Value |
| :--- | :--- | :--- |
| `{tenant_name}` | Resident's full legal name | *Rahul Sharma* |
| `{room_number}` | Room number | *101* |
| `{bed_label}` | Bed identifier code | *101-A* |
| `{amount}` | Formatted dues or transaction amount | *₹6,500* |
| `{due_date}` | Formatted rent due date | *05-Oct-2026* |
| `{hostel_name}` | Configured Hostel or PG name | *Sri Balaji Luxury PG* |
| `{upi_id}` | Owner's UPI VPA for payments | *hostelgrid@okaxis* |
| `{phone}` | Registered resident phone number | *9876543210* |

---

## 2. Standard Production Templates

### 2.1 Pre-Due Rent Reminder
- **Trigger:** Configurable horizon (e.g. 3–5 days prior to monthly due date).
- **Key:** `pref_wa_template_due`
- **Default Content:**
```text
Hello {tenant_name}, this is a gentle reminder from {hostel_name} that your monthly rent of ₹{amount} for Room {room_number} is due on {due_date}. Kindly pay via UPI to {upi_id} to avoid late fines. Thank you!
```

---

### 2.2 Overdue & Breach Notice
- **Trigger:** Accrues daily late fines (e.g. ₹100/day) after grace period expiration (e.g. 3 days past due date).
- **Key:** `pref_wa_template_overdue`
- **Default Content:**
```text
URGENT: Dear {tenant_name}, your rent of ₹{amount} for Room {room_number} is OVERDUE beyond the grace period. Daily late fines are now accruing. Please clear the pending dues immediately via UPI to {upi_id} to avoid disciplinary lockout. — Management, {hostel_name}
```

---

### 2.3 Payment & Rent Receipt
- **Trigger:** Dispatched immediately upon recording a payment in Dues & Collections.
- **Key:** `pref_wa_template_receipt`
- **Default Content:**
```text
Payment Receipt: Received ₹{amount} from {tenant_name} (Room {room_number}) for rent at {hostel_name}. Payment mode: Verified. Thank you for your prompt payment!
```

---

### 2.4 Vacating Settlement Statement
- **Trigger:** Generated at checkout in Vacating Pipeline after deducting unpaid dues and damage fines from security deposit.
- **Key:** `pref_wa_template_vacating`
- **Default Content:**
```text
Departure Statement: Dear {tenant_name}, your checkout from Room {room_number} at {hostel_name} has been processed. Refund/Balance of ₹{amount} has been settled. We wish you the best for your next journey!
```

---

### 2.5 User Complaint / Maintenance Update
- **Trigger:** Dispatched from Incident Diary when updating the status of a resident-reported ticket.
- **Default Content:**
```text
Incident Update: Dear {tenant_name}, your reported complaint regards Room {room_number} at {hostel_name} has been addressed by management. Please check with warden if any further assistance is required.
```
