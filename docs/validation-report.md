# RouteWell Validation Report

Validated against the live Azure deployment on 2026-12-09 using `scripts/verify.sh` and Azure CLI resource queries.

## Baseline connectivity matrix

| Test origin | Destination | Expected | Observed | Evidence |
| :--- | :--- | :--- | :--- | :--- |
| Web VM (`10.10.0.4`) | App VM (`10.10.0.68:3000`) | Allowed | PASS: API returned `app: ok` and `databaseTcp5432: reachable` | `screenshots/command-output/web-to-app-success.txt`; PNG capture pending |
| App VM (`10.10.0.68`) | DB VM (`10.10.0.36:5432`) | Allowed | PASS: TCP 5432 reachable | `screenshots/command-output/app-to-db-success.txt`; PNG capture pending |
| Web VM (`10.10.0.4`) | DB VM (`10.10.0.36:5432`) | Blocked | PASS: TCP 5432 blocked as designed | `screenshots/command-output/web-to-db-blocked.txt`; PNG capture pending |
| Internet browser/client | Web public IP (`20.25.107.130:80`) | Allowed | PASS: RouteWell Web Tier HTML returned | PNG browser capture pending |

## Resource checks

- Resource group and region: PASS — `rg-routewell-capstone`, East US.
- VNet and subnet CIDRs match Phase 0: PASS — VNet `10.10.0.0/16`; Web `10.10.0.0/27`; App `10.10.0.64/26`; DB `10.10.0.32/28`.
- VM private IPs match architecture diagram: PASS — Web `10.10.0.4`; App `10.10.0.68`; DB `10.10.0.36`.
- Only Web NIC has a Public IP resource: PASS — Standard public IP `20.25.107.130`; App and DB have none.
- Deployed user-defined NSG rules match `configs/nsg-rules.json`: PASS — Web 4, App 4, DB 3; 11 total.
- VM state and size: PASS — all three VMs are running on `Standard_F1als_v7`.

## Notes

Normal design divergence: the live region and VM size changed to East US and `Standard_F1als_v7` after Azure capacity restrictions blocked the usable one-vCPU SKUs in the originally attempted regions; the approved security, CIDR, tier, and public-access design is unchanged.

The raw command outputs are retained in `screenshots/command-output/`. 