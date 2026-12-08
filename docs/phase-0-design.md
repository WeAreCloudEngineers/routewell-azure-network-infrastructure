# RouteWell — Consolidated Phase 0 Design Worksheet (Sections 2.1 – 2.4)

**Project:** RouteWell Logistics — Multi-Tier Azure VNet Architecture with Access Control  
**Cohort:** Cloud & DevOps Bootcamp — Group 1 Capstone  
**VNet:** `vnet-routewell` (`10.10.0.0/16`)  
**Status:** Finalized Phase 0 Design Baseline (Consolidated from Subgroup Team Lead Deliverables)

---

## 2.1 CIDR Planning & Subnet Allocation

*Source: [cidr-plan.md](./phase-0/cidr/cidr-plan.md) ([PDF](./phase-0/cidr/cidr-plan.pdf)) | [calculations.md](./phase-0/cidr/calculations.md) — Subgroup Lead: Jah'swill Simeon*

Azure reserves **5 IP addresses** in every IPv4 subnet (the first four and the last), so usable capacity for prefix `/p` is:

$$\text{Usable IPs} = 2^{(32 - p)} - 5$$

| Tier | Subnet Name | Hosts Needed Today | Hosts Needed in 6 Months | Subnet Mask Chosen | CIDR Range | Assignable IP Range | Usable IPs | Planned Demo VM IP | Why This Size (Not Smaller/Larger) |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| **Web** | `snet-web` | 12 | 12 | `/27` (`255.255.255.224`) | `10.10.0.0/27` | `10.10.0.4 – 10.10.0.30` | **27** | `10.10.0.4` | A `/28` yields `16 - 5 = 11` usable IPs (too small for 12 hosts); `/27` is the smallest valid fit (`32 - 5 = 27`). |
| **Application** | `snet-app` | 20 | 40 | `/26` (`255.255.255.192`) | `10.10.0.64/26` | `10.10.0.68 – 10.10.0.126` | **59** | `10.10.0.68` | A `/27` yields `32 - 5 = 27` usable IPs (too small for doubling to 40 hosts); `/26` is the smallest valid fit (`64 - 5 = 59`). |
| **Database** | `snet-db` | 6 | 6 | `/28` (`255.255.255.240`) | `10.10.0.32/28` | `10.10.0.36 – 10.10.0.46` | **11** | `10.10.0.36` | A `/29` yields `8 - 5 = 3` usable IPs (too small for 6 hosts); `/28` is the smallest valid fit (`16 - 5 = 11`). |

- **Non-overlapping alignment:** All three subnets sit on valid CIDR boundaries inside `10.10.0.0/16`, leaving `10.10.0.48 – 10.10.0.63` unallocated and available for future expansion.
- **Why not `/24` everywhere:** A `/24` allocates 251 usable IPs per tier, which is excessive for a 6-host database tier; right-sizing demonstrates deliberate capacity planning.
- **Member supporting research:** [web-tier-hosts.md](./phase-0/cidr/components/web-tier-hosts.md), [app-tier-hosts.md](./phase-0/cidr/components/app-tier-hosts.md), [db-tier-hosts.md](./phase-0/cidr/components/db-tier-hosts.md).

---

## 2.2 NSG Rule Justification

*Source: [nsg-rules.md](./phase-0/nsg/nsg-rules.md) ([PDF](./phase-0/nsg/nsg-rules.pdf)) | [nsg-impact-analysis.md](./phase-0/nsg/nsg-impact-analysis.md) | Machine-readable spec: [configs/nsg-rules.json](../configs/nsg-rules.json)*

One dedicated NSG is attached to each subnet (`nsg-web` → `snet-web`, `nsg-app` → `snet-app`, `nsg-db` → `snet-db`). Lower priority numbers evaluate first, allowing explicit **Allow** rules (priority `100`) to run before explicit **Deny** rules (priority `200`) override Azure's default `AllowVNetInBound` (`65000`) and `AllowVNetOutBound` (`65000`) rules.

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

## 2.3 Public Access Mechanism

*Source: [public-access-justification.md](./phase-0/public-access/public-access-justification.md) — Subgroup Lead: Emmanuel Chinonso Ijeomah | Supporting research: [member2-public-ip-research.md](./phase-0/public-access/member2-public-ip-research.md), [traffic-flow.md](./phase-0/public-access/traffic-flow.md) ([PDF](./phase-0/public-access/traffic-flow.pdf))*

- **Selected Mechanism:** Standard SKU Azure Public IP (static IPv4) associated directly with the Web VM's network interface (NIC), with **no public IPs** on the Application or Database VMs.
- **Design Justification (Consolidated — Emmanuel Ijeomah):**
  > RouteWell will expose its public-facing dispatch application through a Standard SKU Azure Public IP address associated directly with the Web VM's network interface, establishing a single public entry point into the architecture. The Web subnet's Network Security Group (NSG) will explicitly permit inbound HTTP traffic on TCP port 80 while denying unnecessary inbound connections, enforcing the principle of least privilege. The Application and Database VMs will retain private IP addresses only, with NSG rules restricting Web-to-Application communication to TCP port 3000 and Application-to-Database communication to TCP port 5432 while denying direct Web-to-Database access, addressing RouteWell's compliance and network segmentation requirements. A public load balancer and Application Gateway are not required for the initial single-Web-VM deployment, thereby avoiding additional infrastructure costs and operational complexity while satisfying the client's current requirements. Although this design accepts a single point of failure for the initial deployment, future production improvements should include HTTPS with TLS encryption on TCP port 443 and multiple Web VMs behind a suitable load-balancing service to improve security, availability, and scalability.

*(Demo note: HTTP TCP 80 meets the bootcamp demonstration requirement using test data only; production handling real customer data should enforce HTTPS with TLS on TCP 443.)*

---

## 2.4 Network Architecture Diagram

*Source: [routewell-architecture.png](./phase-0/diagram/architecture/routewell-architecture.png) | [RouteWell-Final-Architecture.drawio](./phase-0/diagram/architecture/RouteWell-Final-Architecture.drawio) | [routewell.md](./phase-0/diagram/routewell.md) | [routewell-architecture-explanation.pdf](./phase-0/diagram/architecture/routewell-architecture-explanation.pdf) — Subgroup Lead: Yewande Biobaku*

![RouteWell Multi-Tier Azure VNet Architecture](./architecture.png)

- **VNet Boundary:** `vnet-routewell` (`10.10.0.0/16`)
- **Subnets & Planned VMs:**
  - **Web:** `10.10.0.0/27` (`Web VM`: `10.10.0.4`, Nginx `:80`, Standard SKU Public IP, `nsg-web`)
  - **Application:** `10.10.0.64/26` (`App VM`: `10.10.0.68`, Node.js `:3000`, private IP only, `nsg-app`)
  - **Database:** `10.10.0.32/28` (`DB VM`: `10.10.0.36`, PostgreSQL `:5432`, private IP only, `nsg-db`)
- **Permitted & Blocked Flows:** `Internet → Public IP (TCP 80) → Web → App (TCP 3000) → DB (TCP 5432)`, with `Web → DB (TCP 5432)` explicitly **DENIED** at NSG priority `200`.
- **Unallocated Reserve:** `10.10.0.48 – 10.10.0.63` preserved for expansion.

---

## Phase 0 Technical Review — Engineering Defense Answers

1. **Why did we choose a `/26` subnet for the Application tier instead of `/27`?**  
   Because RouteWell expects to double the application tier from 20 to **40 hosts** within 6 months. After deducting Azure's 5 reserved IP addresses per subnet, a `/27` only provides **27 usable IP addresses** (`32 - 5`), which is too small. A `/26` provides **59 usable IP addresses** (`64 - 5`), making it the smallest subnet that supports 40 hosts.

2. **If Azure already provides connectivity between subnets inside a VNet, why do we need NSGs?**  
   Azure's default VNet routing only handles *reachability*, not *security*. By default, Azure allows broad intra-VNet traffic (`AllowVNetInBound`), which violates RouteWell's least-access compliance requirement. NSGs enforce explicit permission boundaries so only authorized ports (`TCP 80`, `3000`, `5432`) can flow between specific tiers.

3. **Why are we placing a public IP on the Web VM, but not on the Database VM?**  
   The Web tier is intentionally public-facing so customers can reach the dispatch web app on port 80. The Database holds sensitive driver and customer records and must never be directly reachable from the internet; giving it only a private IP removes its public attack surface completely.

4. **What would happen if we removed the explicit VNet deny rule from the Database NSG?**  
   Traffic that does not match the priority `100` `App → DB (TCP 5432)` rule would fall through to Azure's default `AllowVNetInBound` rule (`65000`). That would allow the Web subnet (or any other future subnet in the VNet) to reach the Database subnet directly, breaking tier isolation and violating the compliance requirement.

---

## Group 1 Contributors & Attribution

| Section | Subgroup Lead | Contributors & Supporting Components |
| :--- | :--- | :--- |
| **2.1 CIDR Planning** | **Jah'swill Simeon** *(Group Lead)* | Nkiru Onwudiwe (`web-tier-hosts.md`), Chukwuka Emenike (`app-tier-hosts.md`), Anthony Obeya (`db-tier-hosts.md`), K. Ahmed (`calculations.md`) |
| **2.2 NSG Rules** | **Chimamkpa Oduh** | Consolidated from finalized Phase 0 worksheet; early draft attribution preserved in `docs/phase-0/nsg/components/` |
| **2.3 Public Access** | **Emmanuel Chinonso Ijeomah** | Khaleed Walcott (`member2-public-ip-research.md`), Joshua Ojegbile (`traffic-flow.md/.pdf`), HeltonClef (`components/public-access-mechanism-comparison.md`) |
| **2.4 Architecture Diagram** | **Yewande Biobaku** | Abuya Collins (VNet layout), Akowe Usman (VM placement), Ayodamope Shokunbi (NSG diagram), Adebayo Ayobami (Public IP entry), Cyril Amoke (traffic paths) |
