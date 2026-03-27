# Email Migration Design Document
## Google Workspace & IMAP → OVHcloud MX Plan

**Prepared for:** Claude Code  
**Date:** March 2026  
**Author:** System Administrator

---

## 1. Overview

This document describes the migration of email services from Google Workspace (Gmail) and generic IMAP hosting to OVHcloud MX Plan. The migration involves multiple domains with varying complexity and current providers, and is designed to minimize or eliminate lost mail during cutover.

The organization is based in Canada (Nova Scotia). All OVHcloud services should be provisioned through the Canadian portal: **manager.ca.ovhcloud.com** using the `ovh-ca` API endpoint.

**Before any migration work begins**, a Bichon email archiver instance must be deployed on an OVHcloud VPS and connected to all existing email accounts across all domains. This serves as a safety net — a continuously updated, searchable archive of all email across all domains. If anything goes wrong during migration, nothing is lost. As each domain is migrated to OVHcloud, Bichon is simply updated to point at the new IMAP credentials. See Section 3 for full Bichon details.

**Current email providers by domain group:**

| Domain(s) | Current Provider | Connection Method for Bichon |
|-----------|-----------------|------------------------------|
| `thequeensflorist.ca`, `thebackroom420.ca`, `theatlanticgrowshop.ca` + minor alias domains | **Google Workspace (Gmail)** | IMAP via app password or OAuth2 |
| `twoducks.ca` | Generic IMAP provider | Standard IMAP credentials |
| `kenduck.ca` | Generic IMAP provider | Standard IMAP credentials |
| `jduck.ca` | Generic IMAP provider | Standard IMAP credentials |

---

## 2. Domain Inventory

### 2.1 Primary Business (thebackroom420.ca group)

This is the most complex migration. The current Google Workspace setup uses `thequeensflorist.ca` as the primary domain with several alias domains. During migration, the primary domain will **change** to `thebackroom420.ca`.

| Domain | Current Role | Post-Migration Role |
|--------|-------------|---------------------|
| `thequeensflorist.ca` | Google Workspace primary domain | Mirror domain → redirects to `thebackroom420.ca` |
| `thebackroom420.ca` | Google Workspace alias domain | **New primary domain** — real mailboxes live here |
| `theatlanticgrowshop.ca` | Google Workspace alias domain | Mirror domain → redirects to `thebackroom420.ca` |
| `backroom420.ca` | Additional owned domain | Mirror domain → redirects to `thebackroom420.ca` |
| *(additional minor alias domains)* | Google Workspace alias domains | Mirror domains → redirect to `thebackroom420.ca` |

**Mailbox structure for thebackroom420.ca:**
- 3 real user mailboxes (active employees)
- Several "group" addresses that fan out to multiple users (implemented as multiple redirections from one source address)
- Former employee aliases → redirected to current user mailboxes
- All mirror domains map usernames 1:1 to their `thebackroom420.ca` equivalent

**All outgoing mail** will be sent from `@thebackroom420.ca` addresses only.

### 2.2 twoducks.ca

| Property | Detail |
|----------|--------|
| Domains | `twoducks.ca` only |
| Mailboxes | A few real user accounts |
| Aliases | **Hundreds** of aliases/redirections (this is the high-alias-count domain) |
| Mirror domains | None |
| Complexity | High alias count — key risk area to validate |

### 2.3 kenduck.ca and jduck.ca

| Property | Detail |
|----------|--------|
| Domains | `kenduck.ca`, `jduck.ca` (independent) |
| Mailboxes | A couple of addresses each |
| Aliases | Minimal |
| Mirror domains | None |
| Complexity | Simple — straightforward switch |

---

## 3. Bichon Email Archiver (Deploy First — Phase 0)

### 3.1 Overview

Bichon is a lightweight, self-hosted email archiver written in Rust. It connects to email accounts via IMAP, continuously syncs and indexes all mail into a compressed, searchable local archive, and provides a web UI for browsing and searching. It is **not** an email client — users continue to send and receive mail normally via their regular email client (eM Client). Bichon runs silently in the background as a permanent archive.

**Why deploy Bichon first:**
- Creates a complete, searchable backup of all email across all domains before any migration begins
- If anything goes wrong during cutover, nothing is permanently lost
- After each domain migrates to OVHcloud, simply update Bichon's credentials to point at the new IMAP server — the archive continues seamlessly
- Provides a permanent long-term archive independent of any email provider
- Solves the mailbox storage limit concern (OVHcloud MX Plan caps at 5GB per mailbox) — historical mail lives in Bichon, not on the mail server

### 3.2 Key Features

- Single Docker container, no external dependencies — embeds its own search engine (Tantivy) and metadata store (SQLite)
- Full-text search across all archived accounts simultaneously
- Multi-user with Role-Based Access Control (RBAC) — users can be granted read-only access to their own archived mailbox only
- Transparent compression (~80% storage reduction in real-world deployments)
- Deduplication — the same email archived twice is stored once
- Import from EML, MBOX, and PST files via `bichonctl` CLI — useful for importing Google Takeout exports
- OAuth2 support for Gmail/Google Workspace accounts
- AGPLv3 license — free and open source

### 3.3 Deployment

Deploy on an OVHcloud VPS. A small VPS is sufficient — Bichon is extremely lightweight. Storage requirements depend on email volume; OVHcloud VPS plans support attached additional storage volumes if needed.

**Docker deployment:**
```bash
mkdir -p ./bichon-data
docker run -d \
  --name bichon \
  --restart unless-stopped \
  -p 15630:15630 \
  -v $(pwd)/bichon-data:/data \
  -e BICHON_LOG_LEVEL=info \
  -e BICHON_ROOT_DIR=/data \
  rustmailer/bichon:latest
```

Access the web UI at `http://<vps-ip>:15630`. Put this behind a reverse proxy (e.g. nginx) with HTTPS for production use.

**Default credentials:** Change the admin password immediately after first login via Settings → Profile.

### 3.4 Connecting Email Accounts to Bichon

**For Google Workspace accounts (`thequeensflorist.ca` group):**
1. Generate an **app password** for each account via the Google Admin Console (required since Google disables direct password auth for third-party IMAP)
2. In Bichon web UI, add each account using IMAP:
   - Server: `imap.gmail.com`, Port: `993`, SSL/TLS
   - Username: full email address
   - Password: the app password generated above
3. Alternatively, configure OAuth2 for Google accounts if preferred over app passwords

**For generic IMAP accounts (`twoducks.ca`, `kenduck.ca`, `jduck.ca`):**
1. In Bichon web UI, add each account using IMAP:
   - Server: current provider's IMAP hostname
   - Port: `993` (SSL/TLS) — confirm with current provider if unsure
   - Username: full email address
   - Password: existing account password
2. No app passwords or OAuth2 required — standard IMAP credentials work directly

For all accounts, Bichon will begin syncing immediately after adding. Large mailboxes (especially `twoducks.ca` with 13+ years of history) may take significant time for the initial sync.

### 3.5 Importing Historical Archives

**twoducks.ca (Generic IMAP — 13+ years of history):**
For a large mailbox, an MBOX export/import may be faster than waiting for Bichon's IMAP sync to complete the initial pull. Check if your current IMAP provider supports MBOX or EML export. If so:
1. Export the mailbox from the current provider as MBOX
2. Transfer to the VPS
3. Import via CLI:
```bash
docker exec -it bichon bichonctl import --account user@twoducks.ca --format mbox /path/to/archive.mbox
```
4. After import, connect Bichon to the live IMAP account to catch anything recent and maintain ongoing sync

If your current IMAP provider does not support export, simply let Bichon sync via IMAP — it will get there, just more slowly.

**thebackroom420.ca group (Google Workspace):**
For the Gmail accounts, Google Takeout can provide a faster bulk import path:
1. Export from Google Takeout (select Mail only) — produces `.mbox` files per account
2. Transfer to the VPS
3. Import via `bichonctl` as above, specifying the correct account
4. Connect Bichon to the live Gmail IMAP account for ongoing sync

### 3.6 After Migration — Updating Credentials

When a domain migrates from Gmail to OVHcloud, update Bichon's account settings to point at OVHcloud's IMAP server instead:

| Setting | Gmail | OVHcloud |
|---------|-------|----------|
| IMAP Server | `imap.gmail.com` | `ssl0.ovh.net` |
| Port | `993` | `993` |
| Username | full Gmail address | full OVHcloud address |
| Password | app password | OVHcloud account password |

Bichon will continue syncing from the new location. Mail already archived from Gmail is retained — nothing is lost.

### 3.7 User Access

Each user can be given a Bichon login with read-only access to their own archived mailbox only. They access Bichon via the web UI in a browser — it is separate from their email client.

**Recommended roles:**
- Administrator (you): full access to all accounts, user management, system config
- Regular users: read-only access to their own account's archive only

### 3.8 Backup

Bichon does not yet have native S3 backup support (it is on the project roadmap). However, since all Bichon data lives in a bind-mounted host directory outside the container, backing it up is straightforward.

**Recommended approach: rclone to OVHcloud Object Storage**

OVHcloud Public Cloud offers S3-compatible Object Storage, so backups can stay entirely within OVHcloud infrastructure. Use `rclone` to sync the data directory to an Object Storage bucket on a scheduled basis.

Bichon supports splitting its data across two separate mount points, which is useful for backup purposes:
- **`/envelope`** — search index (can be rebuilt from email data if lost, lower backup priority)
- **`/eml`** — actual email data (critical — must be backed up)

**Docker Compose with split volumes:**
```yaml
services:
  bichon:
    image: rustmailer/bichon:latest
    container_name: bichon
    ports:
      - "15630:15630"
    volumes:
      - ./bichon-data:/data         # config and metadata
      - ./bichon-envelope:/envelope  # search index
      - ./bichon-eml:/eml            # email data (back this up)
    user: "1000:1000"
    environment:
      BICHON_ROOT_DIR: /data
      BICHON_INDEX_DIR: /envelope
      BICHON_DATA_DIR: /eml
      BICHON_LOG_LEVEL: info
```

**Example backup script (`backup_bichon.sh`):**
```bash
#!/bin/bash
# Bichon backup to OVHcloud Object Storage via rclone
# Run via cron, e.g. nightly at 2am

LOG="/var/log/bichon-backup.log"
echo "$(date): Starting Bichon backup" >> $LOG

# Sync email data to S3 (live sync — no need to stop container)
rclone sync /path/to/bichon-eml ovhcloud-s3:bichon-backup/eml/ \
  --log-file=$LOG \
  --log-level INFO

# Also back up config/metadata
rclone sync /path/to/bichon-data ovhcloud-s3:bichon-backup/data/ \
  --log-file=$LOG \
  --log-level INFO

echo "$(date): Backup complete" >> $LOG
```

The search index (`/envelope`) does not need to be backed up — Bichon can rebuild it from the email data if needed, though this takes time for large archives.

**rclone configuration for OVHcloud Object Storage:**
- OVHcloud Object Storage is S3-compatible
- Configure rclone with the OVHcloud endpoint, access key, and secret key from the Public Cloud control panel
- See OVHcloud documentation for Object Storage S3 credentials

Claude Code can assist with writing and scheduling the full backup script, configuring rclone for OVHcloud Object Storage, and setting up monitoring/alerting on backup failures.

### 3.9 Repository Structure Addition

Add a `bichon/` directory to the repository:

```
ovhcloud-email/
├── bichon/
│   ├── docker-compose.yml      # Bichon + nginx reverse proxy
│   ├── nginx.conf              # HTTPS reverse proxy config
│   ├── backup_bichon.sh        # rclone backup script to OVHcloud Object Storage
│   └── README.md               # Setup, credential update, and backup instructions
├── terraform/
│   └── ...
├── scripts/
│   └── ...
└── data/
    └── ...
```

---

## 4. OVHcloud Service Architecture

### 3.1 Hosting Plans Required

One **OVHcloud Web Hosting plan** (with MX Plan included) is required per primary domain. Mirror/alias domains do **not** need their own hosting plans — they are handled via DNS only.

| Hosting Plan | Primary Domain | Approx. Mailboxes Needed |
|-------------|---------------|--------------------------|
| Plan A | `thebackroom420.ca` | 3 (+ unlimited redirections) |
| Plan B | `twoducks.ca` | A few (+ hundreds of redirections) |
| Plan C | `kenduck.ca` | ~2 |
| Plan D | `jduck.ca` | ~2 |

The **Personal Hosting plan** (10 email accounts) should be sufficient for most of these. Verify mailbox counts before ordering.

### 3.2 Email Account vs. Redirection Distinction

**Critical:** Redirections/aliases do NOT count against the email account limit. Only real mailboxes (where a user logs in) consume account slots.

- **Real mailboxes** — consume account slots, have storage, users log in via IMAP/webmail
- **Redirections** — do not consume account slots, are server-side forwarding rules, no storage
- **Groups** — implemented as multiple redirections from one source address to several destinations, each created individually

### 3.3 Mirror Domain Implementation

Mirror domains (e.g. `thequeensflorist.ca` → `thebackroom420.ca`) are implemented purely at the DNS level:

1. Set the mirror domain's **MX records** to point to OVHcloud's mail servers for `thebackroom420.ca`
2. Set up **redirections** within `thebackroom420.ca`'s MX Plan for each username mapping
3. No hosting plan is purchased for mirror domains
4. Mirror domains can remain registered at their current registrar — only DNS changes are needed

---

## 5. Infrastructure as Code

### 4.1 Terraform (OVH Provider)

Use the official OVHcloud Terraform provider (`ovh/ovh`, version `>= 2.7.0`).

**Provider configuration:**
```hcl
terraform {
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.7.0"
    }
  }
}

provider "ovh" {
  endpoint = "ovh-ca"  # Canadian endpoint
}
```

**Credentials** should be provided via environment variables:
```bash
export OVH_ENDPOINT="ovh-ca"
export OVH_APPLICATION_KEY="..."
export OVH_APPLICATION_SECRET="..."
export OVH_CONSUMER_KEY="..."
```

**What Terraform should manage:**
- DNS zone records for all domains (MX, SPF, DKIM, DMARC)
- MX records for mirror domains pointing to primary domain mail servers
- Email account resources (to the extent supported by the OVH provider)
- Any other OVHcloud resources exposed by the provider

**What Terraform cannot currently manage** (as of early 2026):
- Email redirections/aliases (not yet implemented in the OVH Terraform provider — open feature request on GitHub)

### 4.2 Scripting (OVHcloud API)

Redirections and aliases must be managed via the OVHcloud API directly. Use the official OVHcloud Python SDK (`ovh` package).

**Recommended approach:**
- Python scripts using the `ovh` Python SDK
- Scripts should be idempotent (safe to re-run)
- Store alias/redirection definitions as data (e.g. YAML or CSV) separate from the scripts
- Scripts can be called from a Terraform `null_resource` provisioner if desired, to keep everything in one workflow

**Key API endpoints for MX Plan:**
- `GET /email/domain/{domain}/redirection` — list redirections
- `POST /email/domain/{domain}/redirection` — create a redirection
- `DELETE /email/domain/{domain}/redirection/{id}` — delete a redirection
- `GET /email/domain/{domain}/account` — list accounts
- `POST /email/domain/{domain}/account` — create an account

**Redirection payload example:**
```python
client.post('/email/domain/thebackroom420.ca/redirection',
    from_='info@thebackroom420.ca',
    to='alice@thebackroom420.ca',
    localCopy=False  # True if you also want a copy kept at the source address
)
```

**For groups** (fan-out to multiple recipients), create one redirection per recipient from the same source address:
```python
for recipient in ['alice@thebackroom420.ca', 'bob@thebackroom420.ca']:
    client.post('/email/domain/thebackroom420.ca/redirection',
        from_='orders@thebackroom420.ca',
        to=recipient,
        localCopy=False
    )
```

### 4.3 Suggested Repository Structure

```
ovhcloud-email/
├── terraform/
│   ├── providers.tf
│   ├── variables.tf
│   ├── dns_thebackroom420.tf
│   ├── dns_twoducks.tf
│   ├── dns_kenduck.tf
│   ├── dns_jduck.tf
│   ├── dns_mirrors.tf          # MX records for mirror domains
│   └── email_accounts.tf
├── scripts/
│   ├── requirements.txt        # ovh python SDK
│   ├── create_redirections.py  # idempotent redirection creation
│   └── migrate_accounts.py     # helper for OMM bulk migration prep
└── data/
    ├── thebackroom420_redirections.yaml
    ├── thebackroom420_groups.yaml
    ├── twoducks_redirections.yaml
    ├── kenduck_redirections.yaml
    └── jduck_redirections.yaml
```

---

## 6. DNS Configuration

### 5.1 MX Records (Primary Domains)

For each primary domain hosted on OVHcloud, set MX records to OVHcloud's mail servers. Verify the exact hostnames from the OVHcloud Control Panel after provisioning, but they will be in the format:

```
MX  1   mx0.mail.ovh.ca.
MX  5   mx1.mail.ovh.ca.
```

### 5.2 MX Records (Mirror Domains)

Mirror domains should point their MX records to the **same OVHcloud mail servers** as `thebackroom420.ca`. This causes all mail to those domains to be received by OVHcloud, where redirections then forward it to the correct `@thebackroom420.ca` mailbox.

### 5.3 SPF, DKIM, DMARC

Configure for each primary domain after provisioning. OVHcloud provides DKIM key generation through the Control Panel. Typical records:

```
TXT  "v=spf1 include:mx.ovh.ca ~all"
TXT  "v=DMARC1; p=none; rua=mailto:admin@thebackroom420.ca"
```

DKIM TXT record value is generated by OVHcloud and retrieved from the Control Panel.

---

## 7. Migration Sequence

**Phase 0 applies to ALL domains before any other migration work begins.**

### 7.0 Phase 0 — Bichon Deployment (All Domains, Do This First)

1. Provision an OVHcloud VPS
2. Deploy Bichon via Docker (see Section 3)
3. Connect Bichon to **every** email account across all domains:
   - All Google Workspace accounts (`thequeensflorist.ca` / `thebackroom420.ca` group) — via app password or OAuth2
   - All IMAP accounts (`twoducks.ca`, `kenduck.ca`, `jduck.ca`) — via standard IMAP credentials
4. Allow Bichon to complete its initial sync across all accounts
5. For `twoducks.ca`, consider Google Takeout MBOX import for speed (see Section 3.5)
6. Verify the Bichon web UI shows mail being indexed for all accounts
7. **Do not proceed with any domain migration until Bichon is confirmed archiving**

### 7.1 thebackroom420.ca Group (Zero-Loss Strategy)

This migration uses the domain switch (Gmail primary → OVHcloud primary) as a natural migration window.

**Phase 1 — Preparation (no user impact)**
1. Purchase OVHcloud hosting plan for `thebackroom420.ca`
2. Run Terraform to configure DNS zones and email accounts
3. Run redirection scripts to set up all aliases, groups, and former employee mappings
4. Verify mail flow with test messages
5. Configure SPF, DKIM, DMARC

**Phase 2 — Flip mirror domains**
1. Update MX records for `thebackroom420.ca`, `theatlanticgrowshop.ca`, `backroom420.ca`, and all other minor alias domains to point to OVHcloud
2. Mail to these domains now flows into OVHcloud
3. `thequeensflorist.ca` continues flowing into Google Workspace — no mail is lost
4. Monitor for 24-48 hours to confirm delivery

**Phase 3 — Migrate email history**
1. Use OVHcloud Mail Migrator (OMM) in project mode: **omm.ovhcloud.com**
2. Source: Gmail/Google Workspace (Gmail account type)
3. As Google Workspace super administrator, generate app passwords for each user account from the Google Admin Console
4. Set up OMM project to migrate all user mailboxes in bulk
5. Run migration — email history copies across while `thequeensflorist.ca` is still live

**Phase 4 — Final cutover**
1. Once OMM migration is complete, flip MX records for `thequeensflorist.ca` to OVHcloud
2. Update user email client settings (IMAP/SMTP) to OVHcloud servers
3. **Update Bichon credentials** for all accounts in this group to point at OVHcloud IMAP instead of Gmail (see Section 3.6)
4. Monitor for 24-48 hours
5. Cancel Google Workspace subscription

### 7.2 twoducks.ca (Evening Swap)

1. Purchase OVHcloud hosting plan for `twoducks.ca`
2. Run Terraform and redirection scripts
3. Run OMM to migrate email history
4. Flip MX records during low-traffic evening window
5. Update user email client settings
6. **Update Bichon credentials** for `twoducks.ca` accounts to point at OVHcloud IMAP

**Note:** This domain has hundreds of aliases. Validate that OVHcloud does not impose an undocumented redirection limit before or during migration. The redirection script should log counts and any API errors clearly.

### 7.3 kenduck.ca and jduck.ca (Evening Swap)

Simple migrations — same process as twoducks.ca but with minimal aliases. Low risk. Update Bichon credentials after each cutover.

---

## 8. OVHcloud Mail Migrator (OMM)

OMM is used for migrating email history from the **Google Workspace accounts only** (`thebackroom420.ca` group). The generic IMAP domains (`twoducks.ca`, `kenduck.ca`, `jduck.ca`) can be migrated directly via IMAP-to-IMAP using OMM's IMAP source option, or by exporting/importing MBOX files.

- **URL:** https://omm.ovhcloud.com
- **Cost:** Free
- **Source support:** Gmail, Google Workspace, Exchange, Yahoo, IMAP, POP, Zimbra
- **Migrates:** Emails, contacts, calendars, tasks, rules, auto-replies

**For Google Workspace accounts:**
- Administrator can perform migration on behalf of all users
- Generate an **app password** for each user account via Google Admin Console
- Use **project mode** in OMM to handle multiple accounts in a single migration run
- OMM supports **delta sync** — can be re-run to catch any mail that arrived after initial migration

**For generic IMAP accounts (`twoducks.ca`, `kenduck.ca`, `jduck.ca`):**
- Use OMM's IMAP source option
- Provide the current provider's IMAP hostname, port, and user credentials
- Run per account, or use project mode for multiple accounts

---

## 9. User Impact & Client Reconfiguration

After cutover, users will need to update their email client settings:

| Setting | Value |
|---------|-------|
| IMAP Server | `ssl0.ovh.net` |
| IMAP Port | `993` |
| IMAP Encryption | SSL/TLS |
| SMTP Server | `ssl0.ovh.net` |
| SMTP Port | `465` |
| SMTP Encryption | SSL/TLS |
| Username | Full email address |
| Password | Set by administrator in OVHcloud Control Panel |

Webmail access is available at: **https://mail.ovh.ca**

---

## 10. Key Risks & Mitigations

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| Mail lost during migration cutover | Very Low | Bichon archiving all accounts before any migration begins |
| OVHcloud imposes undocumented redirection limit | Unknown | Test with twoducks.ca first; monitor API errors during script execution |
| Mail lost during thequeensflorist.ca cutover | Very Low | Phase 2/3/4 strategy + Bichon already archiving |
| Mail lost during kenduck.ca / jduck.ca cutover | Very Low | Evening swap + Bichon already archiving |
| DKIM/SPF misconfiguration causes delivery failures | Medium | Configure and test before cutover; use mail-tester.com to validate |
| OMM migration incomplete before cutover | Low | Run delta sync after initial migration; Bichon provides backup |
| OVHcloud Canada does not support Email Pro | Confirmed | MX Plan via hosting plan is the chosen approach |
| Bichon VPS data loss | Low | Regular VPS snapshots + backup of bichon-data directory |

---

## 11. Prerequisites Checklist

**Phase 0 — Bichon (complete before anything else)**
- [ ] OVHcloud VPS provisioned
- [ ] Docker installed on VPS
- [ ] Bichon deployed and accessible via web UI
- [ ] App passwords generated for all **Google Workspace** user accounts (thebackroom420.ca group only)
- [ ] IMAP credentials confirmed for all generic IMAP accounts (twoducks.ca, kenduck.ca, jduck.ca)
- [ ] Bichon connected to all Gmail accounts across all domains
- [ ] Initial sync confirmed running for all accounts
- [ ] Bichon admin password changed from default
- [ ] VPS snapshot / backup configured for bichon-data directory
- [ ] OVHcloud Object Storage bucket created for Bichon backups
- [ ] rclone installed and configured with OVHcloud S3 credentials
- [ ] Bichon backup script deployed and scheduled (cron)

**OVHcloud email setup**
- [ ] OVHcloud Canada account created at manager.ca.ovhcloud.com
- [ ] OVHcloud API credentials generated (Application Key, Application Secret, Consumer Key)
- [ ] Terraform installed with OVH provider configured
- [ ] Python installed with `ovh` SDK (`pip install ovh`)
- [ ] Access to DNS management for all domains at current registrar
- [ ] Google Workspace super administrator access confirmed
- [ ] Hosting plans ordered for all four primary domains
- [ ] Alias/redirection data compiled in YAML/CSV format for scripting

---

## 12. Notes for Claude Code

**Bichon:**
- GitHub repository: https://github.com/rustmailer/bichon
- Docker image: `rustmailer/bichon:latest`
- Wiki (permissions, import, etc.): https://github.com/rustmailer/bichon/wiki
- Deploy behind nginx reverse proxy with HTTPS — do not expose port 15630 directly to the internet
- The `bichonctl` CLI tool runs inside the Docker container via `docker exec`
- For Google Workspace IMAP, use app passwords generated from the Google Admin Console
- Bichon data directory should be bind-mounted to the host for easy backup access

**OVHcloud:**
- The OVHcloud Terraform provider resource names and attributes should be verified against the current registry docs at: https://registry.terraform.io/providers/ovh/ovh/latest/docs
- The OVHcloud API for the Canadian endpoint is at: `https://ca.api.ovh.com/1.0/`
- API documentation/console: `https://ca.api.ovh.com/console/`
- The Python SDK is installed via `pip install ovh`
- All redirection scripts should be **idempotent** — check if a redirection already exists before creating it
- Alias data should be stored separately from scripts (YAML or CSV) so it can be edited without touching code
- The exact OVHcloud mail server hostnames for MX records should be retrieved programmatically or from the Control Panel after provisioning, as they may vary
- Password management for new OVHcloud accounts: set via API or Control Panel; do not hardcode in scripts
