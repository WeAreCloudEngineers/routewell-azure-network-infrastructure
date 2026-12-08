\# RouteWell Azure Network Traffic Flow



\## 1. Overview



This diagram illustrates the proposed traffic flow through the RouteWell Azure network infrastructure.



The design follows a three-tier architecture, with controlled public access and private backend communication.



\*\*Note:\*\* Application Gateway WAF\_v2 and the proposed subnet structure are subject to confirmation and approval by SG3 and SG2 respectively.



\## 2. Proposed Traffic Flow Diagram



```mermaid

flowchart TD

&#x20;   A\["Internet / External Users"]

&#x20;   B\["Public Access Layer<br/>Application Gateway WAF\_v2<br/>(Proposed - Pending Approval)"]

&#x20;   C\["Web Tier<br/>Private Backend"]

&#x20;   D\["Application Tier<br/>Private Subnet"]

&#x20;   E\["Database Tier<br/>Private Subnet"]



&#x20;   A -->|"HTTPS - TCP 443"| B

&#x20;   B -->|"Approved Backend Port - TBC"| C

&#x20;   C -->|"Application Port - TBC"| D

&#x20;   D -->|"Database Port - TBC"| E



&#x20;   F\["Administrative Access<br/>Azure Bastion or Approved Restricted Method"]

&#x20;   F -.->|"Controlled Management Access"| C

&#x20;   F -.->|"Subject to Approval"| D

&#x20;   F -.->|"Subject to Approval"| E



&#x20;   G\["Security Controls<br/>NSGs / Least Privilege / Restricted Access"]

&#x20;   G -.-> B

&#x20;   G -.-> C

&#x20;   G -.-> D

&#x20;   G -.-> E

```



\## 3. Traffic Flow Explanation



1\. External users access the approved public entry point using HTTPS.

2\. The public access layer forwards permitted requests to the Web Tier.

3\. The Web Tier communicates with the Application Tier through an approved application port.

4\. The Application Tier communicates with the Database Tier through an approved database port.

5\. The Application and Database tiers remain private and do not accept direct public Internet connections.

6\. Administrative access is restricted to an approved management method.



\## 4. Security Considerations



\- Public access must be limited to the approved entry point.

\- Application and Database VMs should not have public IP addresses.

\- NSGs should restrict communication between tiers to approved ports and sources.

\- Direct Internet access to backend services must be blocked.

\- Administrative access must be restricted and auditable.



\## 5. Pending Confirmations



| Item | Status |

|---|---|

| Public access mechanism | Pending SG3 approval |

| VNet and subnet structure | Pending SG2 confirmation |

| Subnet CIDR ranges | TBC |

| Backend and application ports | TBC |

| Database engine and port | TBC |

| Administrative access method | Pending team confirmation |



