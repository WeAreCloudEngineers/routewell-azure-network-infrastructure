# RouteWell — Controlled NSG Failure Incident Report

## Incident metadata

| Field | Detail |
|---|---|
| Incident date | 9 December 2026 (WAT, UTC+01:00) |
| Recorded preparation time | 02:28:29 WAT (Azure session preparation, **not** the deletion time) |
| Failure-injection observation | Rule deletion verified at **02:38 WAT**; missing-rule screenshot captured at **02:46 WAT** |
| Recovery time | The rule restoration and successful recovery tests occurred **03:18 WAT** |
| Subscription | Routewell Subscription |
| Resource group / region | `rg-routewell-capstone` / `eastus` |
| Affected path | App VM (`10.10.0.68`) → DB VM (`10.10.0.36`), TCP `5432` |
| Subnet NSG | `nsg-db`, associated with the Database subnet `snet-db` |
| Incident type | Authorized, controlled failure injection; not an unplanned production incident |
| Injected change | Deleted `Allow-App-To-DB-Inbound` (priority `100`, inbound TCP `5432`) using `az network nsg rule delete` |
| Resolution | Rule recreated; connectivity and public health recovery confirmed |


## 1. Symptom and impact

The RouteWell team deliberately removed the `Allow-App-To-DB-Inbound` rule from `nsg-db` to test the network's least-privilege design and the team's ability to diagnose an interruption. A subsequent listing of the deployed Database NSG showed only two custom priority-`200` deny rules: `Deny-VNet-Inbound` and `Deny-DB-To-VNet-Outbound`. The inbound allow rule was absent.

A TCP probe executed from `vm-routewell-app` to PostgreSQL at `10.10.0.36:5432` failed after the five-second timeout:

```text
INCIDENT CONFIRMED: App cannot reach DB on TCP 5432; test_exit=124
```

The publicly accessible health endpoint, `http://20.25.107.130/api/health`, continued to return an application JSON response but reported degraded database connectivity:

```json
{"service":"routewell-app","app":"ok","databaseTcp5432":"unreachable"}
```

This demonstrates that the public Web-to-App request path remained accessible while the App-to-DB connection failed. The screenshots do not independently establish the HTTP status code during the degraded response. The probe tested TCP reachability, rather than authenticated PostgreSQL queries.

**Evidence:** [Rule missing](../screenshots/incident/01-rule-missing.png) · [Failed App-to-DB probe](../screenshots/incident/02-app-db-failure.png) · [Degraded public health response](../screenshots/incident/03-public-health-failure.png) · [Raw TCP result](../screenshots/incident/app-to-db-failure.txt) · [NSG inventory](../screenshots/incident/nsg-db-after-injection.txt).

## 2. Investigation trail

The times below record the team's local observation timestamps (WAT) during the controlled drill rather than Azure control-plane resource-change timestamps.

| Time (WAT) | Check performed | Observed result | What it established |
|---|---|---|---|
| 02:38 | Listed `nsg-db` rules after deleting the allow rule | `Allow-App-To-DB-Inbound` absent; priority-`200` `Deny-VNet-Inbound` remained | The live NSG no longer permitted the intended path |
| 02:52 | Ran a TCP `5432` probe from `vm-routewell-app` to `10.10.0.36` | `INCIDENT CONFIRMED`; timeout exit `124` | A new App-to-DB TCP connection failed |
| 02:54 | Requested `http://20.25.107.130/api/health` | `"databaseTcp5432":"unreachable"`, while `"app":"ok"` | The Web-to-App path responded, but the DB dependency was unreachable |
| 03:01 | Checked `vm-routewell-db` power state | `VM running` | Ruled out a powered-off DB VM |
| 03:03 | Ran `systemctl is-active postgresql` and `sudo ss -lntp` on the DB VM | PostgreSQL `active`; listening on `0.0.0.0:5432` and `[::]:5432` | Ruled out a stopped PostgreSQL service or missing TCP listener |
| 03:04 | Compared the intended rule configuration with deployed `nsg-db` rules | Pre-injection configuration included `Allow-App-To-DB-Inbound`; live rule list did not | Identified configuration drift caused by rule deletion |
| 03:05 | Checked `snet-db`'s NSG association | Returned `/providers/Microsoft.Network/networkSecurityGroups/nsg-db` | Verified that the intended Database NSG remained associated with `snet-db` |

**Investigation evidence:** [PostgreSQL service and listener](../screenshots/incident/04-postgresql-healthy.png) · [NSG rule inventory](../screenshots/incident/01-rule-missing.png) · [Database NSG association output](../screenshots/incident/db-subnet-nsg-association.txt) · [Rule configuration before injection](../screenshots/incident/rule-before-injection.json).

## 3. Root cause

The priority-`100` inbound allow rule `Allow-App-To-DB-Inbound` was intentionally deleted from `nsg-db`. This removed permission for TCP `5432` from the Application subnet (`10.10.0.64/26`) to the Database subnet (`10.10.0.32/28`). As a result, the remaining priority-`200` `Deny-VNet-Inbound` rule denied that traffic.

The observed failure was consistent with the intended fail-closed network design, rather than a stopped Database VM or missing PostgreSQL listener.

## 4. Corrective action and recovery evidence

The team recreated `Allow-App-To-DB-Inbound` with the original Phase 0 configuration:

| Rule field | Restored setting |
|---|---|
| NSG / rule name | `nsg-db` / `Allow-App-To-DB-Inbound` |
| Priority | `100` |
| Direction / access | `Inbound` / `Allow` |
| Protocol | `Tcp` |
| Source address / source port | `10.10.0.64/26` / `*` |
| Destination address / port | `10.10.0.32/28` / `5432` |

The post-restoration Azure CLI query confirmed the restored rule had the intended priority, access, direction, source, destination and port. A new TCP probe from the Application VM returned:

```text
RECOVERY CONFIRMED: App can reach DB on TCP 5432
```

The team then ran `bash scripts/verify.sh`, which produced all three expected results:

```text
PASS: Web -> App TCP 3000 is allowed
PASS: App -> DB TCP 5432 is allowed
PASS: Web -> DB TCP 5432 is blocked as designed
```

The public health endpoint also reported the restored dependency:

```json
{"service":"routewell-app","app":"ok","databaseTcp5432":"reachable"}
```

Together, these tests confirm that the App-to-DB connection recovered while direct Web-to-DB access remained blocked.

**Before/after evidence:** [Rule restored and App-to-DB recovery](../screenshots/incident/05-app-db-recovered.png) · [Full regression tests](../screenshots/incident/06-full-verification-after-fix.png) · [Public health recovered](../screenshots/incident/07-public-health-recovered.png) · [Restored rule output](../screenshots/incident/restored-db-rule.txt) · [Raw recovery output](../screenshots/incident/app-to-db-recovered.txt) · [Full regression log](../screenshots/incident/full-verification-after-fix.txt).

## 5. Design reflection

RouteWell's Phase 0 design uses dedicated subnets and narrowly scoped NSG rules to enforce least-privilege traffic between the Web, Application and Database tiers. Removing the single App-to-DB allow rule disrupted an authorized connection, showing that tightly controlled policies can affect availability when misconfigured. However, the documented source subnet, destination subnet, TCP port, rule priority and fallback deny rule made the issue straightforward to isolate. The Database VM and PostgreSQL service continued running, and the public health endpoint exposed degraded dependency connectivity instead of hiding the failure. The design should retain its deny-by-default approach while adding automated NSG configuration-drift detection, change review and post-deployment connectivity tests covering both approved and forbidden traffic paths. These controls would reduce the risk of accidental rule deletion without weakening database isolation.
