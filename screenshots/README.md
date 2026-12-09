# RouteWell Connectivity & Incident Evidence

This directory stores all live Azure validation screenshots and raw CLI outputs referenced by [docs/validation-report.md](../docs/validation-report.md) and [docs/incident-report.md](../docs/incident-report.md).

## 1. Baseline Validation Screenshots
- [routewell-web-tier.png](./routewell-web-tier.png) — Browser showing the public Web Tier (`http://20.25.107.130`, `Web VM: 10.10.0.4`).
- [app-db.png](./app-db.png) — Browser showing `http://20.25.107.130/api/health` returning `{"service":"routewell-app","app":"ok","databaseTcp5432":"reachable"}`.
- [test-output.png](./test-output.png) — Terminal output of `bash scripts/verify.sh` confirming all three tier-to-tier checks (`Web → App` PASS, `App → DB` PASS, `Web → DB` BLOCKED).

## 2. Raw CLI Verification Logs (`command-output/`)
- [public-web-success.txt](./command-output/public-web-success.txt) — Public HTTP `:80` check against Web Tier.
- [web-to-app-success.txt](./command-output/web-to-app-success.txt) — `vm-routewell-web` → `10.10.0.68:3000/health` (PASS).
- [app-to-db-success.txt](./command-output/app-to-db-success.txt) — `vm-routewell-app` → `10.10.0.36:5432` (PASS).
- [web-to-db-blocked.txt](./command-output/web-to-db-blocked.txt) — `vm-routewell-web` → `10.10.0.36:5432` (BLOCKED as designed).

## 3. Controlled NSG Failure Drill (`incident/`)
- `01-rule-missing.png` through `07-public-health-recovered.png` — Step-by-step screenshots of deleting `Allow-App-To-DB-Inbound` on `nsg-db`, observing App-to-DB failure, verifying PostgreSQL health on `vm-routewell-db`, restoring the rule, and confirming full recovery.
- Companion CLI/JSON logs (`rule-before-injection.json`, `nsg-db-after-injection.txt`, `app-to-db-failure.txt`, `postgresql-listener.txt`, `restored-db-rule.txt`, `full-verification-after-fix.txt`, etc.).

> **Security Note:** Never include passwords, access tokens, or SSH private keys in screenshots or captured logs.
