# Connectivity Evidence

Run `scripts/verify.sh` after deployment. It saves the raw Azure Run Command output under `screenshots/command-output/`.

Capture these screenshots while the corresponding output is visible in the terminal:

1. `web-to-app-success.png` — the JSON response plus `PASS: Web -> App TCP 3000 is allowed`.
2. `app-to-db-success.png` — `PASS: App -> DB TCP 5432 is allowed`.
3. `web-to-db-blocked.png` — `PASS: Web -> DB TCP 5432 is blocked as designed` after the five-second timeout.
4. `public-web-success.png` — a browser showing the Web public IP and the RouteWell page.
5. `public-api-health.png` — a browser showing `http://PUBLIC_IP/api/health` with App OK and DB reachable.

Keep the Azure resource group or VM name visible where practical. Do not include passwords, access tokens, or SSH private keys in screenshots.
