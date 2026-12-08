# RouteWell — Multi-Tier Azure VNet Architecture

**Cloud & DevOps Bootcamp — Group 1 Capstone**  
A design-first, 3-tier Microsoft Azure Virtual Network (`10.10.0.0/16`) architecture implementing strict subnet isolation, Network Security Group (NSG) access control, least-privilege routing, and automated Azure CLI provisioning for **RouteWell Logistics**.

---

## Project Overview

This repository houses the Phase 0 architecture design, CIDR allocation, 11-rule NSG security matrix, public access justification, architecture diagrams, Azure CLI/Bash provisioning scripts, and connectivity validation evidence for RouteWell's three-tier network environment:

| Tier | Subnet | CIDR | Usable IPs | Planned VM IP | Service & Access | NSG |
| :--- | :--- | :--- | :---: | :--- | :--- | :--- |
| **Web Tier** | `snet-web` | `10.10.0.0/27` | 27 | `10.10.0.4` | Nginx (`TCP 80`), Standard SKU Public IP | `nsg-web` |
| **Application Tier** | `snet-app` | `10.10.0.64/26` | 59 | `10.10.0.68` | Node.js API (`TCP 3000`), Private IP only | `nsg-app` |
| **Database Tier** | `snet-db` | `10.10.0.32/28` | 11 | `10.10.0.36` | PostgreSQL (`TCP 5432`), Private IP only | `nsg-db` |

> **Methodology:** This project follows a **Design-First (Phase 0)** approach. All CIDR allocations, NSG rule matrices, public access decisions, and architecture diagrams are reviewed and consolidated in [docs/phase-0-design.md](docs/phase-0-design.md) before live Azure provisioning.

---

## Architecture Diagram

![RouteWell Azure Network Architecture](docs/architecture.png)

*Editable draw.io source & full explanation:* [RouteWell-Final-Architecture.drawio](docs/phase-0/diagram/architecture/RouteWell-Final-Architecture.drawio) | [routewell.md](docs/phase-0/diagram/routewell.md) | [routewell-architecture-explanation.pdf](docs/phase-0/diagram/architecture/routewell-architecture-explanation.pdf)

---

## Phase 0 Deliverables (Quick Links)

- **Consolidated Phase 0 Worksheet:** [docs/phase-0-design.md](docs/phase-0-design.md)
- **Section 2.1 — CIDR Planning:** [cidr-plan.md](docs/phase-0/cidr/cidr-plan.md) | [cidr-plan.pdf](docs/phase-0/cidr/cidr-plan.pdf) | [calculations.md](docs/phase-0/cidr/calculations.md)
- **Section 2.2 — NSG Rule Justification:** [nsg-rules.md](docs/phase-0/nsg/nsg-rules.md) | [nsg-rules.pdf](docs/phase-0/nsg/nsg-rules.pdf) | [nsg-impact-analysis.md](docs/phase-0/nsg/nsg-impact-analysis.md) | [configs/nsg-rules.json](configs/nsg-rules.json)
- **Section 2.3 — Public Access Mechanism:** [public-access-justification.md](docs/phase-0/public-access/public-access-justification.md) | [member2-public-ip-research.md](docs/phase-0/public-access/member2-public-ip-research.md) | [traffic-flow.md](docs/phase-0/public-access/traffic-flow.md) ([PDF](docs/phase-0/public-access/traffic-flow.pdf))
- **Section 2.4 — Network Architecture Diagram:** [routewell-architecture.png](docs/phase-0/diagram/architecture/routewell-architecture.png) | [RouteWell-Final-Architecture.drawio](docs/phase-0/diagram/architecture/RouteWell-Final-Architecture.drawio)

---

## Repository Structure

```text
routewell-azure-network-infrastructure/
├── .github/
│   ├── CODEOWNERS                               # Automated PR review routing
│   └── pull_request_template.md                 # Standard PR checklist
├── .env.example                                 # Placeholder environment variables (no secrets)
├── .gitignore                                   # Blocks credentials, keys, and state files
├── CONTRIBUTING.md                              # Official Group 1 4-tier Git workflow
├── README.md                                    # Project overview and quick links
├── configs/
│   └── nsg-rules.json                           # Canonical 11-rule NSG specification (JSON)
├── docs/
│   ├── architecture.png                         # Final exported RouteWell architecture diagram
│   ├── phase-0-design.md                        # Consolidated Phase 0 worksheet (Sections 2.1–2.4)
│   ├── validation-report.md                     # Connectivity tests & troubleshooting log (Week 3)
│   └── phase-0/
│       ├── cidr/                                # Section 2.1: CIDR plan (.md/.pdf) & calculations
│       │   └── components/                      # Member tier-host research (Web, App, DB)
│       ├── nsg/                                 # Section 2.2: NSG rules (.md/.pdf) & impact analysis
│       │   └── components/                      # Member draft attribution
│       ├── public-access/                       # Section 2.3: Public access justification & traffic flow
│       │   └── components/                      # Member comparative research attribution
│       └── diagram/                             # Section 2.4: Final integrated diagram & explanation
│           ├── architecture/                    # Final .drawio, .png, and explanation .pdf
│           └── components/                      # Member VNet, VM placement, and NSG diagram pieces
├── scripts/                                     # Azure CLI & Bash automation scripts (Week 2)
└── screenshots/                                 # Azure Portal & connectivity test evidence (Week 2–3)
```

---

## Setup, Deployment & Teardown (Week 2–3)

1. Copy `.env.example` to `.env` locally (never commit `.env`) and populate your Azure subscription and SSH public key path.
2. Authenticate with Azure CLI: `az login`.
3. Deployment (`scripts/deploy.sh`), connectivity validation (`scripts/test-connectivity.sh`), and teardown (`scripts/teardown.sh`) scripts will be added in Week 2 following Phase 0 approval.

---

## Contributing

All 22 Group 1 contributors must follow the 4-tier Git workflow and Conventional Commits standard documented in [CONTRIBUTING.md](CONTRIBUTING.md).
