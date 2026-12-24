# HostelGrid Backend Architecture & Production Setup Guide
**Authoritative Specification: Django 5.x REST Framework, PostgreSQL 16, Celery 5.x, Redis 7, Multi-Hostel RBAC, Delta Sync Engine & Admin Provisioning Portal**

- **Document Path:** `projects/hostelGrid/docs/backend-setup.md`
- **Target System:** HostelGrid Cloud Backend (Stage 2 Cloud Platform & Delta Sync Hub)
- **Status:** Approved Architecture & Setup Blueprint
- **Jurisdiction & Compliance:** India DPDP Act 2023, RBI UPI Guidelines, Local Data Residency (`ap-south-1` Mumbai / Hyderabad)
- **Primary Stack:** Python 3.12+, Django 5.1+, Django REST Framework (DRF) 3.15+, PostgreSQL 16+, Redis 7.2+, Celery 5.4+

---

## 1. Executive Summary & Architectural Overview

HostelGrid delivers an enterprise-grade cloud backend supporting a fleet of local-first Flutter mobile applications operating across student hostels, working men's/women's hostels, and Paying Guest (PG) accommodations throughout India.

```
+===================================================================================================+
|                              HOSTELGRID CLOUD BACKEND ARCHITECTURE                                |
+===================================================================================================+

       [ Flutter Mobile Clients ]                     [ Super Admin Web Portal ]
     (Local SQLite / Offline-First)                (React / Next.js / Django Admin)
                  |                                               |
                  | TLS 1.3 / mTLS (JWT Bearer)                   | Session / JWT Auth
                  v                                               v
   +---------------------------------------------------------------------------------------------+
   |                       NGINX REVERSE PROXY & SSL TERMINATION (Cloudflare / ALB)              |
   |                       - DDoS Protection & IP Throttling (Nginx ngx_http_limit_req)          |
   |                       - Static & Media Serving (Cloudflare / S3 ap-south-1)                 |
   +----------------------------------------------+----------------------------------------------+
                                                  |
                                                  v
   +---------------------------------------------------------------------------------------------+
   |                         WSGI / ASGI RUNNER: GUNICORN + UVICORN WORKERS                       |
   |                         - 4x Worker Processes per Core (gevent / uvicorn)                    |
   +----------------------------------------------+----------------------------------------------+
                                                  |
         +----------------------------------------+----------------------------------------+
         |                                        |                                        |
         v                                        v                                        v
   +----------------------+               +----------------------+               +-----------------+
   |   DJANGO REST API    |               |  TENANT RBAC & AUTH  |               |  DELTA SYNC HUB |
   | - DRF ViewSets       |               | - CustomUser & Roles |               | - Vector Clocks |
   | - Serializers        |               | - Multi-Hostel Scopes|               | - LWW Conflict  |
   | - Scoped Throttles   |               | - Tenant Middleware  |               | - Batch Outbox  |
   +----------+-----------+               +----------+-----------+               +--------+--------+
              |                                      |                                    |
              +--------------------------------------+------------------------------------+
                                                     |
                                                     v
                                  +------------------------------------+
                                  |     DJANGO ORM / TENANT ROUTER     |
                                  |   (tenant_id Scoped QuerySets)     |
                                  +------------------+-----------------+
                                                     |
                         +---------------------------+---------------------------+
                         |                                                       |
                         v                                                       v
         +-------------------------------+                       +-------------------------------+
         |     POSTGRESQL 16 (PRIMARY)   |                       |    REDIS 7.2 IN-MEMORY CLUSTER|
         | - ap-south-1 Data Residency   |                       | - Cache Backend (django-redis)|
         | - UUIDv4 Primary Keys         |                       | - Celery Message Broker       |
         | - Row-Level Security (RLS)    |                       | - Distributed Rate Limiting   |
         | - WAL Daily Hot Backups       |                       | - Real-time Lock Service      |
         +-------------------------------+                       +---------------+---------------+
                                                                                 |
                                                                                 v
                                                                 +-------------------------------+
                                                                 |     CELERY ASYNC WORKERS      |
                                                                 | - Monthly Rent Generation     |
                                                                 | - Daily Late Fine Engine      |
                                                                 | - WhatsApp Queue Dispatcher   |
                                                                 | - Vacating Turnover Alerts    |
                                                                 +-------------------------------+
```

### 1.1 Core Tenets & Operating Principles
1. **Multi-Hostel Isolation:** Strict row-level multi-tenancy. Every transaction, resident record, bed allocation, and audit log is partitioned by `hostel_id`. No tenant can query or mutate another hostel's data under any condition.
2. **Offline-First Synchronization:** The mobile application writes to local SQLite first. The cloud backend acts as the authoritative delta-sync hub, resolving conflicts via client monotonic revision IDs, timestamps, and Last-Write-Wins (LWW) rules.
3. **Indian DPDP Act (2023) Compliance:** All database servers, persistent volumes, Redis nodes, and offsite backups reside inside Indian territorial boundaries (`AWS ap-south-1` Mumbai / Hyderabad). KYC documents and phone numbers are encrypted at rest with AES-256 (`pgcrypto`).
4. **Resilient Automated Finance:** Nightly automated cron jobs calculate dues, assess daily ₹50 late fines following approved grace periods, and prepare structured WhatsApp notifications.

---

## 2. Django 5.x & Django REST Framework (DRF) Setup

### 2.1 Project Layout & Configuration Hierarchy
The backend uses a production-ready multi-tier configuration layout splitting settings across environments:

```
hostelgrid_backend/
├── manage.py
├── hostelgrid/
│   ├── __init__.py
│   ├── asgi.py
│   ├── wsgi.py
│   ├── celery.py
│   ├── urls.py
│   └── settings/
│       ├── __init__.py
│       ├── base.py
│       ├── local.py
│       ├── production.py
│       └── testing.py
├── apps/
│   ├── authentication/       # CustomUser, JWT tokens, RBAC permissions
│   ├── hostels/              # HostelProfile, Floors, Rooms, Beds
│   ├── residents/            # Resident KYC, admissions, emergency contacts
│   ├── billing/              # Dues, Payments, Late fine policies, UPI
│   ├── incidents/            # Two-tier incident logs & infractions
│   ├── sync_gateway/         # Vector clock sync outbox & delta coordinator
│   └── notifications/        # WhatsApp template engine & webhook dispatchers
├── requirements/
│   ├── base.txt
│   ├── local.txt
│   └── production.txt
└── scripts/
    ├── entrypoint.sh
    └── start_celery.sh
```

### 2.2 Core Dependencies (`requirements/base.txt`)
```text
Django>=5.1,<5.2
djangorestframework>=3.15.2,<3.16
djangorestframework-simplejwt>=5.3.1
django-cors-headers>=4.4.0
django-filter>=24.3
django-redis>=5.4.0
psycopg[binary,pool]>=3.2.1
celery[redis]>=5.4.0
django-celery-beat>=2.7.0
redis>=5.0.8
cryptography>=43.0.1
pydantic>=2.8.2
drf-spectacular>=0.27.2
django-ratelimit>=4.1.0
gunicorn>=23.0.0
```

### 2.3 Django REST Framework Configuration (`settings/base.py`)
```python
REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': (
        'rest_framework_simplejwt.authentication.JWTAuthentication',
        'rest_framework.authentication.SessionAuthentication',
    ),
    'DEFAULT_PERMISSION_CLASSES': (
        'rest_framework.permissions.IsAuthenticated',
        'apps.authentication.permissions.IsHostelTenantMember',
    ),
    'DEFAULT_RENDERER_CLASSES': (
        'rest_framework.renderers.JSONRenderer',
    ),
    'DEFAULT_PARSER_CLASSES': (
        'rest_framework.parsers.JSONParser',
        'rest_framework.parsers.MultiPartParser',
    ),
    'DEFAULT_PAGINATION_CLASS': 'apps.common.pagination.StandardResultsSetPagination',
    'PAGE_SIZE': 50,
    'DEFAULT_THROTTLE_CLASSES': (
        'rest_framework.throttling.AnonRateThrottle',
        'rest_framework.throttling.UserRateThrottle',
        'apps.common.throttling.HostelSyncRateThrottle',
    ),
    'DEFAULT_THROTTLE_RATES': {
        'anon': '30/minute',
        'user': '120/minute',
        'auth': '5/minute',
        'sync': '60/minute',
    },
    'DEFAULT_SCHEMA_CLASS': 'drf_spectacular.openapi.AutoSchema',
    'EXCEPTION_HANDLER': 'apps.common.exceptions.custom_exception_handler',
}

# SimpleJWT Authentication Lifetimes (Aligned with 01 & 05 Security Blueprint)
from datetime import timedelta
SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=15),  # Short-lived access token with sid + sv claims
    'REFRESH_TOKEN_LIFETIME': timedelta(days=7),     # Rotating refresh token bound to UserSession
    'ROTATE_REFRESH_TOKENS': True,
    'BLACKLIST_AFTER_ROTATION': True,
    'ALGORITHM': 'HS256',
    'SIGNING_KEY': SECRET_KEY,
    'AUTH_HEADER_TYPES': ('Bearer',),
    'USER_ID_FIELD': 'id',
    'USER_ID_CLAIM': 'user_id',
}
```

---

## 3. PostgreSQL Database & Storage Engine

### 3.1 Database Settings & Connection Pooling
HostelGrid utilizes PostgreSQL 16 with native `psycopg3` connection pooling and persistent connections to prevent connection starvation during morning bed-allocation spikes.

```python
# settings/production.py
import os

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': os.environ.get('POSTGRES_DB', 'hostelgrid_prod'),
        'USER': os.environ.get('POSTGRES_USER', 'hostelgrid_app'),
        'PASSWORD': os.environ.get('POSTGRES_PASSWORD'),
        'HOST': os.environ.get('POSTGRES_HOST', 'postgres.internal.ap-south-1'),
        'PORT': os.environ.get('POSTGRES_PORT', '5432'),
        'CONN_MAX_AGE': 600,             # Retain connections for 10 minutes
        'CONN_HEALTH_CHECKS': True,      # Validate connection before reuse
        'OPTIONS': {
            'sslmode': 'require',
            'connect_timeout': 5,
            'options': '-c statement_timeout=30000', # 30s query hard limit
        },
    }
}
```

### 3.2 Required PostgreSQL Extensions
Run during initial database provisioning:
```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "btree_gist";
```

### 3.3 DPDP Act Compliance & Data Encryption
- **PII Encryption at Rest:** Resident Aadhaar number, PAN card, and emergency contact details are encrypted at column-level using AES-256 via `pgcrypto` before committing.
- **Data Retention & Shredding:** Upon resident checkout and completion of statutory audit holding (7 years for financial tax compliance under Indian Income Tax Act), KYC binary blobs are permanently overwritten via database zeroization tasks.

---

## 4. Multi-Hostel RBAC (Role-Based Access Control) & Multi-Tenancy

### 4.1 Role Hierarchy & Permissions Matrix
Every user in HostelGrid is authenticated and assigned explicit permissions relative to a specific hostel property:

| Role | Scope | Capabilities |
| :--- | :--- | :--- |
| **SuperAdmin** | Global Platform | Onboard hostels, provision owner accounts, manage global plans, review DPDP audit logs |
| **HostelOwner** | Single Hostel (or Fleet) | Full control over rooms, rent cycles, staff accounts, banking/UPI settings, waivers |
| **HostelManager** | Single Hostel | Admit walk-ins, allocate beds, collect dues, log maintenance, issue WhatsApp reminders |
| **Warden / DeskStaff**| Single Hostel | Bed status inspection, incident logging, check-in verification (no bank UPI editing) |
| **Resident (Future)** | Personal Record | View personal dues ledger, download receipts, report room infractions |

### 4.2 Core Tenant Scoping Base Model
To ensure multi-tenant isolation with zero data contamination across different hostel owners, every relational model extends `TenantModel`:

```python
# apps/common/models.py
import uuid
from django.db import models

class TenantModelManager(models.Manager):
    def get_queryset(self):
        return super().get_queryset().filter(is_deleted=False)

class TenantModel(models.Model):
    """
    Abstract model enforcing tenant isolation, UUIDv4 PKs,
    soft deletion, and sync timestamps across all tables.
    """
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    hostel = models.ForeignKey(
        'hostels.HostelProfile',
        on_delete=models.CASCADE,
        related_name="%(app_label)s_%(class)s_set",
        db_index=True
    )
    is_deleted = models.BooleanField(default=False, db_index=True)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)
    updated_at = models.DateTimeField(auto_now=True, db_index=True)
    sync_version = models.BigIntegerField(default=1, db_index=True)

    objects = TenantModelManager()
    all_objects = models.Manager()

    class Meta:
        abstract = True

    def delete(self, using=None, keep_parents=False):
        self.is_deleted = True
        self.sync_version += 1
        self.save(update_fields=['is_deleted', 'sync_version', 'updated_at'])
```

### 4.3 Tenant Middleware & Security Filtering
```python
# apps/authentication/middleware.py
from django.utils.deprecation import MiddlewareMixin
from django.core.exceptions import PermissionDenied

class TenantHeaderMiddleware(MiddlewareMixin):
    """
    Extracts X-Hostel-ID header and ensures authenticated user has
    explicit permission to operate within this tenant.
    """
    def process_request(self, request):
        hostel_id = request.headers.get('X-Hostel-ID')
        user = getattr(request, 'user', None)

        if not user or not user.is_authenticated:
            return

        if user.is_superuser:
            request.hostel_id = hostel_id
            return

        user_hostels = user.hostel_memberships.filter(is_active=True).values_list('hostel_id', flat=True)
        if hostel_id:
            try:
                from uuid import UUID
                parsed_id = UUID(hostel_id)
                if parsed_id not in user_hostels:
                    raise PermissionDenied("User does not have access to this hostel.")
                request.hostel_id = parsed_id
            except ValueError:
                raise PermissionDenied("Invalid X-Hostel-ID header UUID.")
        else:
            # Fall back to default primary membership
            request.hostel_id = user_hostels.first()
```

---

## 5. Schema & Data Model

The backend schema maps 1-to-1 with HostelGrid's mobile domain model and relational SQLite specification:

```
+---------------------------------------------------------------------------------------------------+
|                                     HOSTELGRID RELATIONAL SCHEMA                                  |
+---------------------------------------------------------------------------------------------------+

     +-----------------------+               +-----------------------+
     |     CustomUser        | 1           N |    HostelMembership   |
     | PK id (UUID)          +---------------+ PK id (UUID)          |
     |    phone_number (UQ)  |               | FK user_id            |
     |    full_name          |               | FK hostel_id          |
     |    is_staff           |               |    role (OWNER/STAFF) |
     +-----------------------+               +-----------+-----------+
                                                         | N
                                                         v 1
     +---------------------------------------------------+-----------------------------------+
     |                                  HostelProfile                                        |
     | PK id (UUID)                                                                          |
     |    name, contact_phone, address, state                                                |
     |    default_upi_id, upi_payee_name                                                      |
     |    reminder_window_days (1..7), grace_period_days (3), daily_late_fine_inr (50)        |
     |    max_unpaid_stay_days (15), enable_due_automation (bool)                            |
     +---+-------------------+-------------------------------+-------------------------------+
         | 1                 | 1                             | 1
         | N                 | N                             | N
         v                   v                               v
+--------+--------+  +-------+-------+             +---------+----------+
|     Floor       |  |   Incident    |             |  WhatsAppTemplate  |
| PK id (UUID)    |  | PK id (UUID)  |             | PK id (UUID)       |
|    floor_number |  |    category   |             |    template_type   |
|    name         |  |    severity   |             |    raw_content     |
+--------+--------+  |    action     |             +--------------------+
         | 1         +---------------+
         v N
+--------+--------+
|      Room       |
| PK id (UUID)    |
|    room_number  |
|    sharing_type | (1..5)
|    room_type    | (AC / Non-AC)
|    base_rent    |
+--------+--------+
         | 1
         v N
+--------+--------+
|      Bed        |
| PK id (UUID)    |
|    bed_label    | (e.g. "101-A")
|    status       | (VACANT, OCCUPIED, NOTICE, HOLD, MAINTENANCE)
+--------+--------+
         | 1
         v 0..1
+--------+--------+------------------------------------------------------------------+
|    Resident                                                                        |
| PK id (UUID)                                                                       |
|    full_name, phone_number, joining_date, rent_cycle_day (1..28)                   |
|    monthly_rent_amount, security_deposit_amount                                    |
|    notice_given_date, expected_vacating_date, vacating_status                      |
+--------+---------------------------------------------------------------------------+
         | 1
         +---------------------------------------+
         | N                                     | N
         v                                       v
+--------+-----------------------+     +---------+-----------------------+
|        DueItem                 |     |         PaymentRecord           |
| PK id (UUID)                   |     | PK id (UUID)                    |
|    due_type (RENT/FINE/CUSTOM) |     |    amount_paid                  |
|    amount_due, amount_paid     |     |    payment_mode (UPI/CASH/BANK) |
|    due_date, status            |     |    reference_number (UTR)       |
|    ptp_date, late_fine_assessed|     |    receipt_number (HG-YYYYMM-X) |
+--------------------------------+     +---------------------------------+
```

### 5.1 Django Model Definitions
```python
# apps/hostels/models.py
from django.db import models
from apps.common.models import TenantModel
import uuid

class BedStatus(models.TextChoices):
    VACANT = 'VACANT', 'Vacant'
    OCCUPIED = 'OCCUPIED', 'Occupied'
    NOTICE = 'NOTICE', 'Under Notice'
    HOLD = 'HOLD', 'Advance Hold'
    MAINTENANCE = 'MAINTENANCE', 'Under Maintenance'

class Bed(TenantModel):
    room = models.ForeignKey('hostels.Room', on_delete=models.CASCADE, related_name='beds')
    bed_label = models.CharField(max_length=10) # e.g. "A", "B", "101-A"
    status = models.CharField(max_length=20, choices=BedStatus.choices, default=BedStatus.VACANT, db_index=True)
    monthly_rent = models.DecimalField(max_digits=10, decimal_places=2)

    class Meta:
        unique_together = ('room', 'bed_label', 'is_deleted')
        indexes = [
            models.Index(fields=['hostel', 'status']),
            models.Index(fields=['room', 'status']),
        ]

    def __str__(self):
        return f"{self.room.room_number}-{self.bed_label} ({self.status})"
```

---

## 6. Celery 5.x + Redis 7 Task Queue

HostelGrid processes mission-critical background jobs through Celery workers and `celery-beat` scheduler.

### 6.1 Redis Configuration (`settings/base.py`)
```python
CELERY_BROKER_URL = os.environ.get('REDIS_URL', 'redis://127.0.0.1:6379/0')
CELERY_RESULT_BACKEND = os.environ.get('REDIS_URL', 'redis://127.0.0.1:6379/1')
CELERY_ACCEPT_CONTENT = ['json']
CELERY_TASK_SERIALIZER = 'json'
CELERY_RESULT_SERIALIZER = 'json'
CELERY_TIMEZONE = 'Asia/Kolkata'
CELERY_ENABLE_UTC = True
CELERY_TASK_TRACK_STARTED = True
CELERY_TASK_TIME_LIMIT = 30 * 60  # 30 minutes hard timeout
CELERY_BROKER_CONNECTION_RETRY_ON_STARTUP = True

# Dedicated Queues
CELERY_TASK_ROUTES = {
    'apps.billing.tasks.generate_monthly_dues': {'queue': 'billing'},
    'apps.billing.tasks.apply_daily_late_fines': {'queue': 'billing'},
    'apps.notifications.tasks.dispatch_whatsapp_batch': {'queue': 'notifications'},
    'apps.sync_gateway.tasks.process_delta_sync': {'queue': 'sync'},
}
```

### 6.2 Periodic Schedule Matrix (`celery-beat`)
```python
from celery.schedules import crontab

CELERY_BEAT_SCHEDULE = {
    'nightly-rent-cycle-generation': {
        'task': 'apps.billing.tasks.generate_monthly_dues',
        'schedule': crontab(hour=0, minute=15), # 12:15 AM IST every morning
    },
    'daily-late-fine-engine': {
        'task': 'apps.billing.tasks.apply_daily_late_fines',
        'schedule': crontab(hour=1, minute=0),  # 01:00 AM IST
    },
    'morning-whatsapp-reminder-dispatch': {
        'task': 'apps.notifications.tasks.dispatch_whatsapp_batch',
        'schedule': crontab(hour=9, minute=0),  # 09:00 AM IST
    },
    'evaluate-vacating-turnovers': {
        'task': 'apps.hostels.tasks.process_vacating_pipeline',
        'schedule': crontab(hour=6, minute=0),  # 06:00 AM IST
    },
}
```

### 6.3 Automated Late Fine Logic (`apps/billing/tasks.py`)
```python
from celery import shared_task
from django.utils import timezone
from datetime import timedelta
from apps.billing.models import DueItem, DueStatus
from apps.hostels.models import HostelProfile

@shared_task(bind=True, max_retries=3, default_retry_delay=60)
def apply_daily_late_fines(self):
    """
    Assesses late fines for all overdue dues past the grace period.
    Default policy: ₹50/day assessed every day past due_date + grace_period_days.
    """
    today = timezone.localdate()
    active_hostels = HostelProfile.objects.filter(is_configured=True)

    for hostel in active_hostels:
        grace_days = hostel.grace_period_days  # default 3 days
        daily_fine = hostel.daily_late_fine_inr  # default ₹50
        
        overdue_items = DueItem.objects.filter(
            hostel=hostel,
            status__in=[DueStatus.PENDING, DueStatus.PARTIALLY_PAID],
            due_date__lt=today - timedelta(days=grace_days)
        )

        for due in overdue_items:
            days_overdue = (today - (due.due_date + timedelta(days=grace_days))).days
            if days_overdue > 0:
                expected_fine = days_overdue * daily_fine
                if due.late_fine_assessed != expected_fine:
                    fine_diff = expected_fine - due.late_fine_assessed
                    due.late_fine_assessed = expected_fine
                    due.total_amount += fine_diff
                    due.save(update_fields=['late_fine_assessed', 'total_amount', 'updated_at'])
```

---

## 7. Rate Limiting (Throttling) & Security

### 7.1 Multi-Tiered Throttling Strategy
To protect the backend from malicious requests, credential brute-forcing, and high-volume sync loops:

1. **Authentication Endpoints (`/api/v1/auth/*`):** 5 requests/minute per IP.
2. **Delta Sync Gateway (`/api/v1/sync/*`):** 60 requests/minute per authenticated hostel.
3. **General CRUD APIs (`/api/v1/beds/`, `/api/v1/dues/`):** 120 requests/minute per authenticated user.
4. **Public Webhooks:** 300 requests/minute per IP with HMAC signature verification.

### 7.2 Custom DRF Throttles (`apps/common/throttling.py`)
```python
from rest_framework.throttling import SimpleRateThrottle

class AuthBurstRateThrottle(SimpleRateThrottle):
    scope = 'auth'
    def get_cache_key(self, request, view):
        return self.get_ident(request)

class HostelSyncRateThrottle(SimpleRateThrottle):
    scope = 'sync'
    def get_cache_key(self, request, view):
        if not request.user.is_authenticated:
            return None
        hostel_id = getattr(request, 'hostel_id', None)
        return f"throttle_sync_{hostel_id}" if hostel_id else None
```

---

## 8. Caching Strategy with Redis

### 8.1 Cache Architecture (`django-redis`)
```python
CACHES = {
    'default': {
        'BACKEND': 'django_redis.cache.RedisCache',
        'LOCATION': os.environ.get('REDIS_CACHE_URL', 'redis://127.0.0.1:6379/2'),
        'OPTIONS': {
            'CLIENT_CLASS': 'django_redis.client.DefaultClient',
            'CONNECTION_POOL_KWARGS': {'max_connections': 100},
            'SOCKET_CONNECT_TIMEOUT': 5,
            'SOCKET_TIMEOUT': 5,
            'IGNORE_EXCEPTIONS': True,  # Graceful fallback to database on Redis outage
        },
        'KEY_PREFIX': 'hostelgrid'
    }
}
```

### 8.2 Key Cache Targets & Expiry Windows
- **Bed Matrix 2D Grid (`hostel:{id}:bed_matrix`):** Cached for 15 minutes. Invalidated immediately via Django signals when any `Bed` or `Resident` updates.
- **Dashboard Financial KPIs (`hostel:{id}:kpis`):** Cached for 5 minutes. Aggregates total collections, pending dues, occupancy rate, and turnover counts.
- **Spot Availability Engine Cache:** Pre-calculated room vacancy combinations cached for 1 hour.

### 8.3 Signal-Based Cache Invalidation
```python
# apps/hostels/signals.py
from django.db.models.signals import post_save, post_delete
from django.dispatch import receiver
from django.core.cache import cache
from apps.hostels.models import Bed

@receiver([post_save, post_delete], sender=Bed)
def invalidate_bed_matrix_cache(sender, instance, **kwargs):
    cache_key = f"hostelgrid:hostel:{instance.hostel_id}:bed_matrix"
    kpi_key = f"hostelgrid:hostel:{instance.hostel_id}:kpis"
    cache.delete_many([cache_key, kpi_key])
```

---

## 9. Django Super Admin Provisioning Portal

The Django Admin panel is customized as the **Super Admin Provisioning Portal**, decoupling property onboarding and credential issuance from unverified public signups.

```
+===================================================================================================+
|                          SUPER ADMIN PROVISIONING WORKFLOW                                        |
+===================================================================================================+

   1. Onboard Property       2. Provision Owner         3. Generate Token         4. App Launch
  +--------------------+    +--------------------+    +--------------------+    +-------------------+
  | Super Admin enters |    | System creates     |    | SMS / WhatsApp OTP |    | Owner logs into   |
  | Hostel Name, GSTIN,|--->| CustomUser and     |--->| or secure one-time |--->| Flutter app with  |
  | Floor/Bed layout & |    | HostelMembership   |    | activation link    |    | provisioned creds |
  | UPI configuration  |    | with 'OWNER' role  |    | dispatched to owner|    | & begins sync     |
  +--------------------+    +--------------------+    +--------------------+    +-------------------+
```

### 9.1 Custom Admin Capabilities
1. **Property Provisioning Wizard:** Form capturing hostel name, owner contact, room distribution, and pre-configuring floors and bed letters automatically.
2. **Tenant Scoping for Staff Users:** Standard staff users accessing the admin panel see only records belonging to their assigned hostel via overridden `get_queryset()` methods.
3. **Emergency Waiver Actions:** "Waive Late Fines", "Force Bed Release", and "Export DPDP Tenant Audit Report" buttons available as administrative batch actions.
4. **Audit Log Inspection:** Read-only chronological trail of all mobile sync transactions, UTR payment verifications, and incident escalations.

### 9.2 Custom Admin Implementation Example
```python
# apps/hostels/admin.py
from django.contrib import admin
from django.utils.html import format_html
from apps.hostels.models import HostelProfile, Room, Bed

@admin.register(HostelProfile)
class HostelProfileAdmin(admin.ModelAdmin):
    list_display = ('name', 'contact_phone', 'default_upi_id', 'is_configured', 'created_at')
    search_fields = ('name', 'contact_phone', 'default_upi_id')
    readonly_fields = ('id', 'created_at', 'updated_at')

    def get_queryset(self, request):
        qs = super().get_queryset(request)
        if request.user.is_superuser:
            return qs
        return qs.filter(id__in=request.user.hostel_memberships.values('hostel_id'))

@admin.register(Bed)
class BedAdmin(admin.ModelAdmin):
    list_display = ('bed_label', 'room', 'hostel', 'colored_status', 'monthly_rent')
    list_filter = ('status', 'hostel')
    search_fields = ('bed_label', 'room__room_number')

    def colored_status(self, obj):
        colors = {
            'VACANT': '#10B981',      # Emerald Green
            'OCCUPIED': '#3B82F6',    # Monarch Blue
            'NOTICE': '#F59E0B',      # Amber
            'HOLD': '#8B5CF6',        # Purple
            'MAINTENANCE': '#EF4444', # Rose Red
        }
        return format_html(
            '<span style="background-color: {}; color: white; padding: 3px 8px; border-radius: 4px; font-weight: bold;">{}</span>',
            colors.get(obj.status, '#6B7280'),
            obj.get_status_display()
        )
    colored_status.short_description = 'Bed Status'
```

---

## 10. Step-by-Step Installation & Deployment Runbook

### 10.1 Environment Variables Specification (`.env.production`)
```bash
# Core Django
DJANGO_SETTINGS_MODULE=hostelgrid.settings.production
SECRET_KEY=generate-a-cryptographically-secure-50-character-secret-key-here
DEBUG=False
ALLOWED_HOSTS=api.hostelgrid.in,admin.hostelgrid.in

# Database (PostgreSQL 16)
POSTGRES_DB=hostelgrid_prod
POSTGRES_USER=hostelgrid_app
POSTGRES_PASSWORD=your-secure-postgres-password
POSTGRES_HOST=postgres-primary.internal.ap-south-1
POSTGRES_PORT=5432

# Cache & Celery (Redis 7.2)
REDIS_URL=redis://:your-redis-password@redis-master.internal:6379/0
REDIS_CACHE_URL=redis://:your-redis-password@redis-master.internal:6379/2

# Security & CORS
CORS_ALLOWED_ORIGINS=https://admin.hostelgrid.in,https://hostelgrid.in
CSRF_TRUSTED_ORIGINS=https://api.hostelgrid.in,https://admin.hostelgrid.in

# WhatsApp Business API / Webhook Credentials
WHATSAPP_API_ENDPOINT=https://graph.facebook.com/v21.0/
WHATSAPP_PHONE_NUMBER_ID=your-whatsapp-phone-number-id
WHATSAPP_ACCESS_TOKEN=your-system-user-access-token
```

### 10.2 Installation Sequence
```bash
# 1. Clone repository and initialize Python 3.12 virtualenv
git clone https://github.com/hostelgrid/hostelgrid-backend.git /srv/hostelgrid
cd /srv/hostelgrid
python3.12 -m venv venv
source venv/bin/activate

# 2. Upgrade pip and install production dependencies
pip install --upgrade pip
pip install -r requirements/production.txt

# 3. Apply database migrations
python manage.py migrate

# 4. Collect static files for Admin portal and API docs
python manage.py collectstatic --no-input

# 5. Provision initial Super Admin user
python manage.py createsuperuser --phone_number="+919876543210" --full_name="Platform Admin"
```

### 10.3 Process Execution with Systemd
Create systemd unit files for Gunicorn web server, Celery worker, and Celery Beat scheduler:

#### A. Web Server: `/etc/systemd/system/hostelgrid-api.service`
```ini
[Unit]
Description=HostelGrid Django Gunicorn Application Server
After=network.target postgresql.service redis.service

[Service]
User=hostelgrid
Group=www-data
WorkingDirectory=/srv/hostelgrid
ExecStart=/srv/hostelgrid/venv/bin/gunicorn \
    --workers 4 \
    --worker-class uvicorn.workers.UvicornWorker \
    --bind 127.0.0.1:8000 \
    --access-logfile /var/log/hostelgrid/gunicorn-access.log \
    --error-logfile /var/log/hostelgrid/gunicorn-error.log \
    hostelgrid.asgi:application
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

#### B. Celery Worker: `/etc/systemd/system/hostelgrid-celery.service`
```ini
[Unit]
Description=HostelGrid Celery Async Task Worker
After=network.target redis.service

[Service]
User=hostelgrid
Group=www-data
WorkingDirectory=/srv/hostelgrid
ExecStart=/srv/hostelgrid/venv/bin/celery -A hostelgrid worker -l INFO -c 4 -Q billing,notifications,sync,celery
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

#### C. Celery Beat: `/etc/systemd/system/hostelgrid-beat.service`
```ini
[Unit]
Description=HostelGrid Celery Beat Periodic Scheduler
After=network.target redis.service

[Service]
User=hostelgrid
Group=www-data
WorkingDirectory=/srv/hostelgrid
ExecStart=/srv/hostelgrid/venv/bin/celery -A hostelgrid beat -l INFO --scheduler django_celery_beat.schedulers:DatabaseScheduler
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

### 10.4 Nginx Reverse Proxy Configuration (`/etc/nginx/sites-available/hostelgrid`)
```nginx
upstream hostelgrid_upstream {
    server 127.0.0.1:8000;
    keepalive 32;
}

server {
    listen 80;
    server_name api.hostelgrid.in admin.hostelgrid.in;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name api.hostelgrid.in admin.hostelgrid.in;

    ssl_certificate /etc/letsencrypt/live/api.hostelgrid.in/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.hostelgrid.in/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;

    client_max_body_size 20M;

    location /static/ {
        alias /srv/hostelgrid/staticfiles/;
        expires 30d;
        add_header Cache-Control "public, no-transform";
    }

    location /media/ {
        alias /srv/hostelgrid/media/;
        expires 7d;
        add_header Cache-Control "private";
    }

    location / {
        proxy_pass http://hostelgrid_upstream;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 60s;
        proxy_connect_timeout 10s;
    }
}
```

### 10.5 Health Check & Smoke Verification Endpoints
The backend provides automated health verification routes:
- `GET /health/live/`: Returns `HTTP 200 OK` if the Python process is responding.
- `GET /health/ready/`: Executes a test query (`SELECT 1`) against PostgreSQL and a `PING` against Redis. Returns `HTTP 200 {"status": "healthy", "postgres": "connected", "redis": "connected"}` or `HTTP 503 Service Unavailable`.

---

## 11. Universal `POST` Idempotency, HLD/LLD Design Patterns & 7-Tier Verification Reference

> **Canonical Plan Cross-Reference**: See `hostelgrid-django/plans/00-MASTER-INDEX-AND-14-DAY-ROADMAP.md` and `01-BACKEND-CONCEPTS-RECAP-AND-SECURITY-ARCHITECTURE.md` for full architectural diagrams and implementation blueprints.

### 11.1 Universal `POST` Idempotency (`Idempotency-Key`)
- Every state-mutating `POST` endpoint (`admissions`, `dues/collect`, `dues/custom`, `rooms`, `beds/hold`, `incidents`, `user-logs`, `super-admin/*`, `sync/bootstrap`) requires an `Idempotency-Key: <uuid-v4>` header.
- **State Machine (`IdempotencyRecord`)**:
  - `IN_PROGRESS`: Locked via Redis `SET NX EX 30` + PostgreSQL `(user_id, endpoint, idempotency_key)` unique constraint. Concurrent duplicate in-flight requests return `409 Conflict` (`IDEMPOTENCY_IN_PROGRESS`).
  - `COMPLETED`: Replaying the same `Idempotency-Key` with an identical `SHA-256` canonical JSON body hash returns the stored response (`200`/`201`) with `X-Idempotent-Replayed: true` and zero duplicate database side effects.
  - `Payload Mismatch`: Reusing an `Idempotency-Key` with a modified payload returns `422 Unprocessable Entity` (`IDEMPOTENCY_PAYLOAD_MISMATCH`).
  - `FAILED`: On unhandled `5xx`, the lock is released so the client can safely retry.

### 11.2 HLD & LLD Design Patterns Summary
- **HLD Patterns**: Modular Monolith (11 apps), 4-Layer Service Architecture (`Views -> Serializers -> Services -> Models`), Shared-Schema Multi-Tenancy (`property_id` + `PropertyContextMiddleware`), Defense-in-Depth 8-Stage Security Pipeline, Transactional Outbox (`transaction.on_commit`), Cache-Aside with Deterministic Eviction, Offline-First 9-Table SQLite Sync, and CQRS-Lite Read/Write Split.
- **LLD Patterns**: Strategy Pattern (billing/settlement calculators), State Pattern (`Bed.status` & `Due.status`), Chain of Responsibility (middleware & DRF permission chain), Decorator Pattern (`@idempotent_post`, `@require_permission`), Template Method (`BaseResponseMixin`), Factory (`CustomUserManager`), Observer (`on_commit` hooks), Proxy (`EncryptedPIIField` `AES-256-GCM` + `HMAC-SHA256` blind index), Pessimistic Concurrency (`select_for_update` + `pg_advisory_xact_lock`), and Specification (`Q` filters).

### 11.3 7-Tier Testing & Evidence Standard
1. **Unit Tests (`pytest -m unit`)**: `DecimalField(max_digits=12, decimal_places=2)` math, notice refund override, `AES-256-GCM` + blind index, `AuditLog` hash chain.
2. **Validation Tests (`pytest -m validation`)**: Serializer bounds, state transitions, and `Idempotency-Key` (`422` missing, `200/201` replay, `422` payload mismatch, `409` in-flight).
3. **Integration & Regression Tests (`pytest --cov=apps --cov-fail-under=90`)**: Full 5-role workflows + 9-table Flutter SQLite `bootstrap` & `pull`.
4. **Vulnerability & Security Tests (`pytest -m security`)**: Cross-tenant IDOR (`403`), JWT `sid`/`sv` kill-switch, OTP brute-force lockout (`429`), append-only `AuditLog` trigger.
5. **Load & Concurrency Tests (`pytest -m concurrency` + Locust)**: 10-thread parallel race tests on `admit_resident()`, `collect_due()`, `append_audit_log()`, and `Idempotency-Key`.
6. **UI & Portal E2E Tests (Playwright)**: `STAFF` SSR portal & `SUPER_ADMIN` permission toggle matrix.
7. **Manual Smoke & Evidence Pack**: OpenAPI `/api/schema/`, `/health/live/`, `/health/ready/`, and `X-Idempotent-Replayed` evidence stored in `docs/evidence/<run-id>/`.

