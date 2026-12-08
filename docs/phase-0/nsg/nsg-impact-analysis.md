# 2.2 — NSG Impact Analysis & Technical Review Notes

**Project:** RouteWell — Multi-Tier Azure VNet Architecture  
**Phase:** Phase 0 — Design  
**Reference:** [nsg-rules.md](./nsg-rules.md)

---

## 1. Why Subnet Isolation Alone Is Not Enough

Azure automatically creates system routes inside a Virtual Network (`10.10.0.0/16`) so every subnet can reach every other subnet. In addition, every newly created Azure NSG ships with built-in default rules:

| Default Rule | Direction | Priority | Source | Destination | Action |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `AllowVNetInBound` | Inbound | `65000` | `VirtualNetwork` | `VirtualNetwork` | Allow |
| `AllowAzureLoadBalancerInBound` | Inbound | `65001` | `AzureLoadBalancer` | `*` | Allow |
| `DenyAllInBound` | Inbound | `65500` | `*` | `*` | Deny |
| `AllowVNetOutBound` | Outbound | `65000` | `VirtualNetwork` | `VirtualNetwork` | Allow |
| `AllowInternetOutBound` | Outbound | `65001` | `*` | `Internet` | Allow |
| `DenyAllOutBound` | Outbound | `65500` | `*` | `*` | Deny |

**Key takeaway:** Routing answers *"Where should this packet go?"*; NSGs answer *"Should this packet be allowed through?"* Because `AllowVNetInBound` (`65000`) and `AllowVNetOutBound` (`65000`) permit broad east–west traffic across all subnets by default, RouteWell enforces explicit `Deny` rules at **priority `200`** on every tier's NSG, while carving out only required application flows at **priority `100`**.

---

## 2. Failure & Security Impact Analysis

| Scenario / Rule Change | Immediate Impact | Security / Availability Consequence |
| :--- | :--- | :--- |
| Remove `nsg-web` Inbound `100` (`Internet → Web :80`) | Traffic falls through to `DenyAllInBound` (`65500`) | **Availability failure:** Customers cannot reach the RouteWell dispatch web portal. |
| Remove `nsg-web` Outbound `100` (`Web → App :3000`) or `nsg-app` Inbound `100` | Requests hit priority `200` VNet Deny | **Availability failure:** Web VM cannot proxy API calls to the App VM (`10.10.0.68:3000`). |
| Remove `nsg-app` Outbound `100` (`App → DB :5432`) or `nsg-db` Inbound `100` | Requests hit priority `200` VNet Deny | **Availability failure:** App VM cannot query PostgreSQL on DB VM (`10.10.0.36:5432`). *(Ideal scenario for the Week 3 controlled failure incident report.)* |
| Remove `nsg-db` Inbound `200` (`VNet → DB Any Deny`) | Traffic falls through to `AllowVNetInBound` (`65000`) | **Compliance breach:** Web VM (`10.10.0.4`) or any future subnet can reach the Database subnet directly, breaking 3-tier isolation. |
| Remove `nsg-web` Outbound `200` or `nsg-app` Outbound `200` | Traffic falls through to `AllowVNetOutBound` (`65000`) | **Weakened defense-in-depth:** A compromised Web or App host can scan or initiate unauthorized lateral connections inside the VNet. |
| Remove `nsg-db` Outbound `200` (`DB → VNet Any Deny`) | Traffic falls through to `AllowVNetOutBound` (`65000`) | **Weakened least-access:** A compromised DB host could initiate outbound connections into other VNet tiers (note: keeping priority `200` does **not** break legitimate App → DB queries because NSGs are stateful). |

---

## 3. Phase 0 Technical Review — NSG Defense Answers

1. **If Azure already provides connectivity between subnets inside a VNet, why do we need NSGs?**  
   Azure's default VNet routing only handles *reachability*, not *security*. By default, Azure allows broad intra-VNet traffic (`AllowVNetInBound`), which violates RouteWell's least-access compliance requirement. NSGs enforce explicit permission boundaries so only authorized ports (`TCP 80`, `3000`, `5432`) can flow between specific tiers.

2. **What would happen if we removed the explicit VNet deny rule from the database NSG?**  
   Traffic that does not match the priority `100` `App → DB (TCP 5432)` rule would fall through to Azure's default `AllowVNetInBound` rule (`65000`). That would allow the Web subnet (or any other future subnet in the VNet) to reach the Database subnet directly, breaking tier isolation and violating the compliance requirement.
