# zero-touch-archive

Automated PostgreSQL backup and restore verification stack built with Terraform, Docker, Ansible, Flask, and Nagios. Backups are only marked `VERIFIED` after they are restored into a scratch database and row counts match production.

## How It Works

1. **Terraform** (`terraform/`) spins up a Docker network (`backup-net`), a shared `backups` volume, and four containers: `postgres-prod`, `postgres-scratch`, `dashboard`, and `nagios`.
2. **Dashboard** (`dashboard/`) runs the backup job on a schedule (default every 10 minutes) or on demand and shows backup history and checksum status.
3. **Ansible** (`ansible/`) dumps the `shop` database, records its SHA-256 hash, restores it into `postgres-scratch`, compares table row counts, and writes a JSON status file to `/backups`.
4. **Nagios** (`nagios/`) runs `check_backup.sh` to verify the latest backup succeeded, is recent, and still matches its SHA-256 checksum.

## Prerequisites

- Docker
- Terraform

## Quick Start

```bash
cd terraform
terraform init
terraform apply
```

- **Dashboard:** http://localhost:8080
- **Nagios:** http://localhost:8081 (login: `nagiosadmin` / `nagios`)

## Teardown

```bash
cd terraform
terraform destroy
```
