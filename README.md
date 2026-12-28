# n8n AI Customer Support & CRM Automation (Gemini + PostgreSQL)

## Problem
Customer support teams handling incoming messages manually face three recurring bottlenecks:
1. **Wasted time & inconsistent triage:** Reading, categorizing, and prioritizing free-form customer messages manually is repetitive and slow.
2. **Messy CRM data:** Without automated customer deduplication, repeat customers get logged multiple times or complaints are stored without linking back to customer profiles.
3. **Delayed response to urgent issues:** High-priority complaints (damaged goods, missing packages, refund requests) sit passively in a database unless someone checks it constantly.

## Solution
![Workflow Preview](workflow_preview.png)

This end-to-end n8n automation (`ai_customer_support_crm.json`) connects a **Webhook API**, **Google Gemini Structured JSON Output**, a **relational PostgreSQL database (Supabase)**, and **real-time alert routing**:

1. **Receive Message (`Webhook POST`)**: accepts incoming customer requests (`name`, `email`, `message`) in JSON format (tested via `send_message.py`).
2. **Fail-Fast Input Validation (`Validate Input` → `Send Validation Error`)**: checks 4 conditions with `AND` (`name` not empty, `email` not empty, `email` contains `@`, `message` not empty). Invalid payloads immediately return **`400 Bad Request`** before calling the LLM — saving API tokens and protecting database integrity.
3. **AI Classification (`Classify Message` → `Parse AI Output`)**: calls **Google Gemini (`gemini-3.5-flash-lite`)** via `Header Auth` (`x-goog-api-key`) using `responseMimeType: "application/json"` and `responseSchema` to guarantee 4 structured fields (`kategori`, `urgensi`, `ringkasan`, `balasan_pelanggan`), with **Retry On Fail** and **`502` Error Handling (`Send AI Error`)** if the AI service is unavailable.
4. **Relational CRM Storage (`Is Complaint?` → `Upsert Customer` → `Save Complaint to Postgres`)**:
   - Only genuine complaints (`KELUHAN`) enter the CRM storage pipeline; inquiries, orders, and off-topic messages (`LAINNYA`) return immediately without polluting the complaints table.
   - **`Upsert Customer`** performs an idempotent `Insert or Update` on `customers` matched by `UNIQUE (email)` (with Retry On Fail), preventing duplicate customer profiles while returning the customer's `id`.
   - **`Save Complaint to Postgres`** inserts a new complaint record into `customer_complaints` linked via Foreign Key **`customer_id`** so full complaint history per customer is preserved (1-to-Many relationship).
5. **High-Priority Alerting (`Is High Priority?` → `Send High Priority Alert`)**:
   - Complaints rated `TINGGI` automatically trigger a real-time `POST` alert (`alert_type`, `complaint_id`, `customer_name`, `customer_email`, `summary`) to a support webhook (Slack/Discord/Webhook.site).
   - Configured with **`On Error: Continue`** as a non-critical step: even if the alert channel is temporarily down, the customer still receives a clean **`200 OK`** response (`Send Response`) because their complaint is already safely stored in PostgreSQL.

## Database Architecture
The workflow uses a normalized 2-table PostgreSQL schema (see [`schema.sql`](schema.sql)):
- **`customers`** (`id`, `name`, `email UNIQUE`) — 1 row per unique customer email (updated via Upsert).
- **`customer_complaints`** (`id`, `customer_id FK`, `customer_name`, `message`, `priority`, `status DEFAULT 'OPEN'`, `created_at DEFAULT NOW()`) — 1 row per complaint (always inserted as a new record).

## Tools & Stack
- **n8n v2.36.0** (Webhook, IF, HTTP Request, Edit Fields, Postgres, Respond to Webhook)
- **Google Gemini API** (`gemini-3.5-flash-lite` — Structured JSON Output)
- **PostgreSQL / Supabase** (Session Pooler, `UNIQUE` constraint, Foreign Key 1-to-Many, Upsert)
- **Python 3** (`requests`) for automated end-to-end Webhook testing

## Files
- `ai_customer_support_crm.json` — Exported n8n workflow (safe to share; uses credential references with no hardcoded API keys or DB passwords).
- `schema.sql` — Reproducible PostgreSQL schema (`customers` + `customer_complaints` + sample `JOIN` query).
- `send_message.py` — Python test script to trigger the Webhook with valid or invalid payloads.
- `workflow_preview.png` — Visual diagram of the complete 12-node workflow.

## How to Run
1. Run `schema.sql` in your PostgreSQL / Supabase SQL Editor to create the `customers` and `customer_complaints` tables.
2. Import `ai_customer_support_crm.json` into n8n.
3. Configure two credentials in n8n:
   - **Header Auth** (`Gemini API Key` → `x-goog-api-key`) attached to `Classify Message`.
   - **Postgres** (`Postgres account` → Supabase Session Pooler credentials with SSL enabled) attached to `Upsert Customer` and `Save Complaint to Postgres`.
4. Replace the placeholder URL in `Send High Priority Alert` with your Slack, Discord, or Webhook.site URL.
5. Click **Execute workflow** in n8n, update `webhook_url` in `send_message.py`, and run:
   ```bash
   py send_message.py
   ```

## Result
- **Zero wasted AI tokens** on malformed inputs (`400 Bad Request` fail-fast validation).
- **Zero duplicate customer profiles** thanks to `UNIQUE (email)` + idempotent PostgreSQL Upsert, while preserving every individual complaint via Foreign Key (`customer_id`).
- **Instant escalation** of high-priority complaints to the support team without blocking customer responses if the notification channel experiences downtime.
