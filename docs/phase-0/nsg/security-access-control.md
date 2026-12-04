

\## 2.3 Public Access Mechanism and Network Security Architecture



\### 1. Overview



RouteWell will use a controlled public access mechanism to allow external users to reach the application securely. The network design follows a defence-in-depth and least-privilege approach.



The intended architecture separates the Web, Application, and Database tiers. The Application and Database tiers are intended to remain private and must not be directly accessible from the public Internet.



The final subnet configuration, CIDR ranges, and public access mechanism are subject to confirmation by the relevant project groups.



\### 2. Proposed Network Structure



The proposed design uses an Azure Virtual Network (VNet) with separate subnets for the following tiers:



\- \*\*Web Tier:\*\* Hosts the publicly accessible web application components.

\- \*\*Application Tier:\*\* Hosts backend application services and accepts traffic only from approved Web Tier sources.

\- \*\*Database Tier:\*\* Hosts database services and accepts traffic only from approved Application Tier sources.



The number of subnets, subnet names, and CIDR ranges are pending confirmation from SG2.



\### 3. Public Access Mechanism



Azure Application Gateway WAF\_v2 is the preferred option currently under consideration for public application access. It has not yet been formally approved by SG3.



If selected, the proposed traffic flow will be:



1\. External users connect to the public frontend of the Application Gateway over HTTPS.

2\. The Application Gateway forwards approved requests to the Web Tier using its private IP address.

3\. The Web Tier communicates with the Application Tier through an approved application port.

4\. The Application Tier communicates with the Database Tier through an approved database port.



The Application and Database tiers will not expose public IP addresses or accept direct Internet connections.



If another public access mechanism is selected, the traffic flow and corresponding security rules will be updated to reflect that decision.



\### 4. Security Boundaries



\- Public access must terminate at the approved public entry point.

\- Backend services must not be exposed directly to the Internet.

\- Communication between tiers must be restricted to approved source and destination ranges and ports.

\- Network Security Groups (NSGs) will enforce the required inbound and outbound restrictions.

\- Administrative access must use an approved restricted management method.



\### 5. Outstanding Design Details



The following details remain subject to confirmation:



| Item                          | Status                    |

| ----------------------------- | ------------------------- |

| Public access mechanism       | Pending SG3 approval      |

| VNet and subnet structure     | Pending SG2 confirmation  |

| Subnet CIDR ranges            | TBC                       |

| Web Tier backend port         | TBC                       |

| Application Tier service port | TBC                       |

| Database engine and port      | TBC                       |

| Administrative access method  | Pending team confirmation |























\# RouteWell – Security and Access Control



\## 1. Introduction



This document describes the proposed Network Security Group (NSG) rules and access control measures for the RouteWell multi-tier Azure Virtual Network architecture.



The objective is to ensure that the Web, Application and Database tiers communicate only through authorised network connections.



The design follows the principle of least privilege: only necessary traffic should be permitted, while unauthorised access is denied.



\## 2. Network Security Group Rules

\### Proposed Network Security Group (NSG) Rules



The following rules represent the proposed security policy for the RouteWell network. They are subject to confirmation of the public access mechanism, subnet structure, and service ports by SG2 and SG3.



| Priority | Direction | Source | Destination | Protocol/Port | Action |

|---|---|---|---|---|---|

| 100 | Inbound | Application Gateway subnet (if selected) | Web subnet | Approved backend port (TBC) | Allow |

| 110 | Inbound | Internet | Web subnet | Any | Deny direct public access |

| 120 | Inbound | Trusted admin IP or Azure Bastion | Approved management target | Approved management port (TBC) | Allow, subject to approval |

| 100 | Inbound | Web subnet | Application subnet | Application port (TBC) | Allow |

| 100 | Inbound | Application subnet | Database subnet | Database port (TBC) | Allow |

| 200 | Inbound | VirtualNetwork | Application subnet | Any | Deny |

| 200 | Inbound | VirtualNetwork | Database subnet | Any | Deny |



\*\*Additional considerations:\*\*



\- If Application Gateway WAF\_v2 is not selected, the public access rules must be revised to match the approved alternative.

\- HTTP port 80 should only be permitted where required for an approved HTTPS redirection design.

\- SSH (TCP 22) must not be exposed to unrestricted Internet access.

\- Application and Database VMs should not have public IP addresses.

\- NSG priorities, source ranges, destination ranges, and service ports must be validated against the final network design.

\- Azure NSGs include default rules. The proposed deny rules must be checked against those defaults and the intended traffic flows before deployment.

\*\*Important:\*\* Application and Database ports must be confirmed with the development team before implementation. For example, TCP 8080 may be used by an application, while TCP 5432 is commonly used by PostgreSQL. These are examples, not confirmed project requirements.



The allow rules must have higher priority than the corresponding deny rules. In Azure NSGs, a lower priority number is evaluated first.



The explicit VirtualNetwork deny rules are important because Azure has default rules that allow VNet traffic. These deny rules prevent unauthorised internal connections, including direct Web-to-Database traffic.



\## 3. Public Inbound Ports



The Web tier is the only tier intended to accept public application traffic.



\- \*\*TCP 443 (HTTPS):\*\* Allows users to securely access the RouteWell application.

\- \*\*TCP 80 (HTTP):\*\* Optional. Used only to redirect HTTP requests to HTTPS.

\- \*\*TCP 22 (SSH):\*\* Administration only. Access must be restricted to an approved administrator IP address or managed through Azure Bastion.



SSH must not be exposed to the entire internet.



No public inbound access should be permitted directly to the Application or Database VMs.



\## 4. Keeping the Application VM Private



The Application VM will:



\- Be deployed inside the private Application subnet.

\- Use a private IP address.

\- Have no public IP address.

\- Accept application traffic only from the authorised Web subnet on the approved application port.

\- Deny other unauthorised inbound Virtual Network traffic.



This ensures that external users cannot directly access the Application VM.



\## 5. Keeping the Database VM Private



The Database VM will:



\- Be deployed inside the private Database subnet.

\- Use a private IP address.

\- Have no public IP address.

\- Accept database connections only from the Application subnet on the approved database port.

\- Deny other unauthorised inbound Virtual Network traffic.



The Web tier must not connect directly to the Database tier.



This separation protects RouteWell's database from direct internet exposure and unnecessary internal access.



\## 6. Administrative Access



Administrative access should be restricted to authorised personnel.



Where available and approved, Azure Bastion can provide secure administrative access without exposing SSH directly to the public internet.



If direct SSH access is necessary, the source must be restricted to an approved administrator IP address.



\## 7. Coordination with Subgroup 2



The following information must be confirmed with Subgroup 2 before the rules are finalised:



1\. Web subnet CIDR range.

2\. Application subnet CIDR range.

3\. Database subnet CIDR range.

4\. Application listening port.

5\. Database engine and listening port.

6\. Approved administrative access method.



The NSG source and destination subnet ranges must match the final network design.



\## 8. Security Justification



The proposed security design:



\- Limits public access to the Web tier.

\- Protects the Application and Database tiers using private IP addressing.

\- Prevents direct internet access to the Database VM.

\- Restricts communication between tiers to required ports.

\- Prevents unrestricted internal Virtual Network access.

\- Reduces the risk of unauthorised access and data exposure.



Azure NSGs are stateful, meaning return traffic for permitted connections is automatically allowed.



\## 9. Conclusion



The proposed NSG configuration provides controlled communication between RouteWell's network tiers.



By exposing only the necessary public services, restricting internal traffic and keeping the Application and Database VMs private, the architecture reduces the risk of unauthorised access and supports secure multi-tier network segmentation.



\## 10. References



\- Microsoft Learn – \[Network Security Groups overview](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-groups-overview)

\- Microsoft Learn – \[How Network Security Groups filter network traffic](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-group-how-it-works)

\- Microsoft Learn – \[Manage Network Security Groups](https://learn.microsoft.com/en-us/azure/virtual-network/manage-network-security-group)

