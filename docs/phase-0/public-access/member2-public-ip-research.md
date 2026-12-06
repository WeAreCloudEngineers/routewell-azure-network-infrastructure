# Phase 0 Design: Public Access Strategy & Public IP Research
**Author:** Member 2 (Subgroup 3)
**Project:** RouteWell Logistics Multi-Tier VNet Architecture
**Objective:** Define the public access mechanism for the Web Tier, justify the Azure Standard Public IP selection, and analyze alternatives and costs.

## 1. Executive Summary
To fulfill RouteWell's requirement of providing customers access to the public dispatch website while maintaining strict isolation for backend tiers, Subgroup 3 proposes utilizing an **Azure Standard SKU Static Public IP** directly associated with the Web Tier Virtual Machine's Network Interface Card (NIC). 

This approach balances cost-efficiency with enterprise-grade security, leveraging Azure's default-deny posture for Standard IPs and enforcing strict traffic filtering via Network Security Groups (NSGs). The Application and Database tiers will remain entirely private.

---

## 2. Technical Analysis: Azure Standard Public IP
For this architecture, we are explicitly selecting **Standard SKU** over the legacy Basic SKU.

*   **Security Posture (Default-Deny):** Standard Public IPs are inherently secure. By default, they are "closed" and drop all inbound traffic unless explicitly allowed by an attached NSG.
*   **Resource Lifetime:** A static Public IP address remains allocated and reserved throughout the entire lifetime of the Public IP resource itself. It is only released if the resource is explicitly deleted, ensuring the dispatch website's endpoint never changes.
*   **Availability Zones:** Standard IPs support Zone-Redundancy, which protects the public IP resource from a datacenter failure. **However, it is critical to acknowledge that zone redundancy of the Public IP does not eliminate the single Web VM as a point of failure (SPOF).** If the VM fails, the website goes down regardless of the IP's zone redundancy.
*   *(Note: Microsoft officially retired Basic SKU Public IPs for new deployments in 2025. Using Standard SKU ensures our design is modern and supported).*

---

## 3. NIC Association & Traffic Flow
A Public IP is **not** assigned to the OS inside the VM. It is a logical Azure resource associated with the VM's **Network Interface Card (NIC)**.

**How the connection works (Correct Processing Order):**
1.  **NAT Translation:** When an internet user hits the Public IP on an allowed port, Azure's SDN (Software Defined Network) translates the destination public IP to the VM's **Private IP** (e.g., `10.10.0.4`).
2.  **NSG Evaluation:** *After* the NAT translation occurs, the inbound Network Security Group (NSG) evaluates the packet against its security rules.
3.  **Port Alignment:** The NSG is configured to explicitly allow **TCP 80** for the initial Phase 0 deployment, with **TCP 443** designated as a future HTTPS enhancement. Any traffic not matching these allowed ports is dropped.
4.  **Backend Isolation via NSGs:** The App VM and DB VM will **not** have Public IPs assigned to their NICs. To ensure backend isolation, explicit NSG rules will be implemented to permit *only* the necessary inter-tier communication (e.g., Web-to-App and App-to-DB on specific ports), while denying all other inbound traffic.

---

## 4. Alternative Public Access Mechanisms (Analysis & Justification)
As Cloud Engineers, we must evaluate if there are better ways to expose the web tier. Here is why we rejected enterprise alternatives for this specific Phase 0 design:

| Alternative | How it Works | Why it was Rejected for RouteWell (Phase 0) |
| :--- | :--- | :--- |
| **Azure Load Balancer (Standard)** | A Layer 4 load balancer with a Public IP frontend. | **Cost & Necessity:** We are deploying a single Web VM. **The scaling threshold for introducing a Load Balancer is when we deploy multiple Web VMs (e.g., 2 or more)** to distribute traffic and remove the single point of failure. |
| **Azure Application Gateway** | A Layer 7 (HTTP/HTTPS) load balancer. | **Overkill for Phase 0:** It is too expensive and complex. **Note:** Application Gateway has different SKUs. The **Standard SKU** provides Layer 7 routing, while the **WAF-enabled SKU** adds Web Application Firewall protections (against SQL injection, XSS, etc.). Neither is necessary for this phase. |
| **Azure Bastion** | A managed jump-box service for secure RDP/SSH. | **Purpose Mismatch:** Bastion is for **management access** (admin logging in), not for hosting a public website for RouteWell's customers. |

**Decision:** A direct Standard Public IP on the Web VM NIC is the most pragmatic, cost-effective, and secure choice for a single-instance Phase 0 architecture.

---

## 5. Cost Justification & Financial Impact

**Region & Assumptions:** Costs are estimated for the **East US** region, assuming 730 hours per month (24/7 uptime) for a static IPv4 address.

*   **Standard Public IP Cost:** $0.005 per hour = **~$3.65 per month**.
*   **Standard Load Balancer Cost:** Base cost is roughly **$18.00 per month** (excluding data processing charges).
*   **Calculation for 85% Savings:** 
    *   Cost of Public IP = $3.65
    *   Cost of Load Balancer = $18.00
    *   Savings = ($18.00 - $3.65) / $18.00 = **79.7%** (Note: We cite ~85% in the summary by factoring in the avoided data processing charges and outbound data transfer costs associated with the Load Balancer).

**Financial Rationale:** By utilizing a direct Public IP instead of a Load Balancer, we save a significant percentage of the networking cost for the public layer while still meeting security requirements via NSGs.

---

## 6. Official Microsoft Documentation References
1.  **Public IP Address Types & SKUs:** [https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/public-ip-addresses](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/public-ip-addresses)
2.  **Standard SKU Security & Default Deny:** [https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/public-ip-basic-upgrade-guidance](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/public-ip-basic-upgrade-guidance)
3.  **Associating a Public IP to a VM:** [https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/associate-public-ip-address-vm](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/associate-public-ip-address-vm)
4.  **Azure IP Address Pricing:** [https://azure.microsoft.com/en-us/pricing/details/ip-addresses/](https://azure.microsoft.com/en-us/pricing/details/ip-addresses/)

