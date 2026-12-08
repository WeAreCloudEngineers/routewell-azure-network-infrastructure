# 2.2 — NSG Rule Justification

**Project:** RouteWell — Multi-Tier Azure VNet Architecture  
**Phase:** Phase 0 — Design  
**VNet Address Space:** `10.10.0.0/16`

---

## Overview

One dedicated Network Security Group (NSG) is attached to each subnet (`nsg-web`, `nsg-app`, `nsg-db`). Lower priority numbers evaluate first, allowing explicit **Allow** rules (priority `100`) to run before explicit **Deny** rules (priority `200`) override Azure's default `AllowVNetInBound` (`65000`) and `AllowVNetOutBound` (`65000`) rules.

| NSG | Associated Subnet | Subnet CIDR | Tier Role |
| :--- | :--- | :--- | :--- |
| **`nsg-web`** | `snet-web` | `10.10.0.0/27` | Public-facing Web Tier (`Web VM`: `10.10.0.4`, Nginx `:80`) |
| **`nsg-app`** | `snet-app` | `10.10.0.64/26` | Private Application Tier (`App VM`: `10.10.0.68`, Node.js `:3000`) |
| **`nsg-db`** | `snet-db` | `10.10.0.32/28` | Private Database Tier (`DB VM`: `10.10.0.36`, PostgreSQL `:5432`) |

---

## Complete NSG Rule Matrix (11 Rules)

| NSG & Priority | Direction | Source Tier | Dest Tier | Port(s) | Action | Why This Rule Exists / What Breaks Without It |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `nsg-web` (100) | Inbound | Internet | Web (`10.10.0.0/27`) | TCP 80 | Allow | Permits public HTTP traffic to Nginx; without it, default inbound restrictions block all public web requests. |
| `nsg-web` (200) | Inbound | VNet (`VirtualNetwork`) | Web (`10.10.0.0/27`) | Any | Deny | Overrides Azure's default `AllowVNetInBound`; without it, unwanted internal VNet traffic could reach web-tier ports. |
| `nsg-app` (100) | Inbound | Web (`10.10.0.0/27`) | App (`10.10.0.64/26`) | TCP 3000 | Allow | Allows Web tier to call the Node.js backend API; without it, the App NSG's VNet deny rule blocks backend requests. |
| `nsg-app` (200) | Inbound | VNet (`VirtualNetwork`) | App (`10.10.0.64/26`) | Any | Deny | Blocks unauthorized internal traffic to the App tier; without it, traffic matches Azure's broad default VNet allow rule. |
| `nsg-db` (100) | Inbound | App (`10.10.0.64/26`) | DB (`10.10.0.32/28`) | TCP 5432 | Allow | Permits the App tier to query PostgreSQL; without it, the application cannot initiate authorized database connections. |
| `nsg-db` (200) | Inbound | VNet (`VirtualNetwork`) | DB (`10.10.0.32/28`) | Any | Deny | Enforces strict DB isolation; without it, direct Web → DB traffic would be permitted by Azure's default VNet allow rule. |
| `nsg-web` (100) | Outbound | Web (`10.10.0.0/27`) | App (`10.10.0.64/26`) | TCP 3000 | Allow | Allows outbound API calls from Web to App; without it, the Web NSG's outbound VNet deny rule blocks requests to the app. |
| `nsg-web` (200) | Outbound | Web (`10.10.0.0/27`) | VNet (`VirtualNetwork`) | Any | Deny | Prevents lateral movement from Web to other subnets; removing it restores broad outbound intra-VNet access under Azure defaults. |
| `nsg-app` (100) | Outbound | App (`10.10.0.64/26`) | DB (`10.10.0.32/28`) | TCP 5432 | Allow | Allows outbound PostgreSQL queries from App to DB; without it, the App NSG's outbound VNet deny rule blocks database requests. |
| `nsg-app` (200) | Outbound | App (`10.10.0.64/26`) | VNet (`VirtualNetwork`) | Any | Deny | Restricts unnecessary outbound internal traffic from App; removing it restores broad Azure default outbound VNet permissions. |
| `nsg-db` (200) | Outbound | DB (`10.10.0.32/28`) | VNet (`VirtualNetwork`) | Any | Deny | Prevents the DB tier from initiating outbound VNet connections (stateful return traffic still works); removing it weakens least-access. |

---

## Per-NSG Breakdown (Azure Implementation Reference)

### 1. `nsg-web` (`snet-web` — `10.10.0.0/27`)
- **Inbound**
  - `100` — `Allow-Internet-HTTP-Inbound`: `Internet` → `10.10.0.0/27`, `TCP`, Dest Port `80`, **Allow**
  - `200` — `Deny-VNet-Inbound`: `VirtualNetwork` → `10.10.0.0/27`, `*`, Dest Port `*`, **Deny**
- **Outbound**
  - `100` — `Allow-Web-To-App-Outbound`: `10.10.0.0/27` → `10.10.0.64/26`, `TCP`, Dest Port `3000`, **Allow**
  - `200` — `Deny-Web-To-VNet-Outbound`: `10.10.0.0/27` → `VirtualNetwork`, `*`, Dest Port `*`, **Deny**

### 2. `nsg-app` (`snet-app` — `10.10.0.64/26`)
- **Inbound**
  - `100` — `Allow-Web-To-App-Inbound`: `10.10.0.0/27` → `10.10.0.64/26`, `TCP`, Dest Port `3000`, **Allow**
  - `200` — `Deny-VNet-Inbound`: `VirtualNetwork` → `10.10.0.64/26`, `*`, Dest Port `*`, **Deny**
- **Outbound**
  - `100` — `Allow-App-To-DB-Outbound`: `10.10.0.64/26` → `10.10.0.32/28`, `TCP`, Dest Port `5432`, **Allow**
  - `200` — `Deny-App-To-VNet-Outbound`: `10.10.0.64/26` → `VirtualNetwork`, `*`, Dest Port `*`, **Deny**

### 3. `nsg-db` (`snet-db` — `10.10.0.32/28`)
- **Inbound**
  - `100` — `Allow-App-To-DB-Inbound`: `10.10.0.64/26` → `10.10.0.32/28`, `TCP`, Dest Port `5432`, **Allow**
  - `200` — `Deny-VNet-Inbound`: `VirtualNetwork` → `10.10.0.32/28`, `*`, Dest Port `*`, **Deny**
- **Outbound**
  - `200` — `Deny-DB-To-VNet-Outbound`: `10.10.0.32/28` → `VirtualNetwork`, `*`, Dest Port `*`, **Deny**

---

## Operational Notes
- **Stateful Filtering:** Azure NSGs are stateful. Return traffic for an allowed connection (e.g., DB → App response on an established TCP 5432 session, or App → Web response on TCP 3000) is automatically permitted without needing reverse-direction rules.
- **Administrative Access:** No public SSH rule (TCP 22) is opened to the Internet in this baseline policy. During deployment and configuration, use `az vm run-command invoke` (via the Azure VM Agent) or a temporary, single-IP SSH allow rule (e.g., priority `110`) that is removed or documented prior to final compliance testing.
- **Production Hardening:** Port `80` meets the bootcamp demo requirement; production handling real customer data should enforce HTTPS with TLS on TCP `443`.
