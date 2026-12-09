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
│   ├── validation-report.md                     # Live Azure connectivity & resource validation report
│   ├── incident-report.md                       # Controlled NSG failure drill & recovery postmortem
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
├── scripts/
│   ├── deploy.sh                                # End-to-end Azure CLI provisioning script
│   ├── verify.sh                                # Live tier-to-tier connectivity verification script
│   ├── teardown.sh                              # Safe Resource Group deletion script
│   └── cloud-init/                              # Cloud-init VM bootstrap specs (web, app, db)
└── screenshots/
    ├── README.md                                # Index of baseline & incident evidence
    ├── routewell-web-tier.png                   # Browser proof of public Web Tier (:80)
    ├── app-db.png                               # Browser proof of /api/health (App -> DB reachable)
    ├── test-output.png                          # Terminal proof of scripts/verify.sh (all 3 checks)
    ├── command-output/                          # Raw CLI verification logs
    └── incident/                                # Controlled failure screenshots (01–07) & CLI logs
```

---

## Setup, Deployment & Teardown (Week 2–3)

### Prerequisites

- Azure CLI 2.91 or later and a Bash environment (Git Bash, WSL, Linux, macOS, or Azure Cloud Shell).
- Permission to create resource groups, networks, public IPs, NICs, and VMs in the target subscription.
- An SSH key pair. Generate one with `ssh-keygen -t ed25519` if needed. The private key is never read by these scripts.
- Enough regional quota for three `Standard_F1als_v7` Linux VMs (three vCPUs total). Change `VM_SIZE` in `.env` only if that SKU is unavailable.

Do not put an Azure password in this repository or pass it on a command line. Sign in interactively:

```bash
az login --use-device-code
az account set --subscription <your-subscription-id>
az account show --query '{user:user.name, subscription:name, id:id}' --output table
```

The last command must show the intended account and subscription before deployment.

### Deploy

```bash
cp .env.example .env
# Review .env, especially the subscription, region, resource-group name, and SSH public-key path.
bash scripts/deploy.sh
```

The deployment script performs these steps in order:

1. Verifies authentication and selects the configured subscription.
2. Refuses to overwrite a populated resource group; an existing empty group may be reused after a failed regional preflight.
3. Creates `rg-routewell-capstone`, the three NSGs, and exactly the 11 approved user-defined rules.
4. Creates `vnet-routewell` (`10.10.0.0/16`) and the Web `/27`, App `/26`, and DB `/28` subnets.
5. Creates one Standard static public IP for the Web NIC only, then NICs with private IPs `.4`, `.68`, and `.36`.
6. Creates one Ubuntu Linux VM per subnet and configures Nginx `:80`, Node.js `:3000`, and PostgreSQL `:5432` through cloud-init.
7. Prints the Web public URL.

**Build-divergence note:** because Azure VNets created with post-March-2026 APIs default to private subnets, the script explicitly enables nonprivate/default outbound access for package bootstrap; this adds no inbound public endpoint, and App/DB still have no Public IP resource.

**Region note:** live deployment moved to East US after Azure reported capacity restrictions for the usable one-vCPU VM families in UK South and North Europe, while West Europe rejected new resources for this subscription. A capacity probe confirmed `Standard_F1als_v7` in East US. Region and VM size were not Phase 0 security decisions, so the VNet, subnet, NSG, addressing, and public-access design are unchanged.

### Validate and capture evidence

```bash
bash scripts/verify.sh
```

The script waits for cloud-init and runs the tests from inside the source tier using Azure Run Command:

- Web (`10.10.0.4`) to App (`10.10.0.68:3000`) must succeed.
- App (`10.10.0.68`) to DB (`10.10.0.36:5432`) must succeed.
- Web (`10.10.0.4`) to DB (`10.10.0.36:5432`) must fail and is reported as a pass for the security control.

Raw output is saved in `screenshots/command-output/`. Follow [screenshots/README.md](screenshots/README.md) for the required terminal/browser captures. Run verification before any failure injection so the baseline evidence remains separate.

### Teardown

```bash
bash scripts/teardown.sh
```

The script checks the subscription, shows the exact resource-group target, and requires typing its full name before requesting asynchronous deletion.

## NSG Rules Mapped to the Phase 0 Worksheet

The canonical machine-readable values are in [configs/nsg-rules.json](configs/nsg-rules.json). The implementation below maps one-for-one to the justification in [Phase 0 section 2.2](docs/phase-0-design.md#22-nsg-rule-justification); no SSH or other convenience rule is created.

| Implemented rule | NSG / priority / direction | Phase 0 justification |
| :--- | :--- | :--- |
| `Allow-Internet-HTTP-Inbound` | Web / 100 / Inbound | Exposes only Nginx TCP 80 to public clients. |
| `Deny-VNet-Inbound` | Web / 200 / Inbound | Overrides Azure's broad default intra-VNet inbound allow. |
| `Allow-Web-To-App-Outbound` | Web / 100 / Outbound | Permits the approved Web-to-App API path on TCP 3000. |
| `Deny-Web-To-VNet-Outbound` | Web / 200 / Outbound | Blocks all other Web lateral movement, including Web-to-DB. |
| `Allow-Web-To-App-Inbound` | App / 100 / Inbound | Lets only the Web subnet reach the Node.js API on TCP 3000. |
| `Deny-VNet-Inbound` | App / 200 / Inbound | Blocks other intra-VNet traffic that Azure would allow by default. |
| `Allow-App-To-DB-Outbound` | App / 100 / Outbound | Permits the approved App-to-PostgreSQL path on TCP 5432. |
| `Deny-App-To-VNet-Outbound` | App / 200 / Outbound | Blocks all other App-initiated intra-VNet traffic. |
| `Allow-App-To-DB-Inbound` | DB / 100 / Inbound | Lets only the App subnet query PostgreSQL on TCP 5432. |
| `Deny-VNet-Inbound` | DB / 200 / Inbound | Overrides Azure's default and enforces DB isolation from Web and future subnets. |
| `Deny-DB-To-VNet-Outbound` | DB / 200 / Outbound | Prevents DB-initiated lateral connections; stateful replies remain allowed. |

Azure also displays built-in NSG defaults at priorities `65000` and above. Those are platform rules, not extra rules created by this project.

## Validation & Incident Exercise

- **Baseline Validation Report:** [docs/validation-report.md](docs/validation-report.md) documents the live Azure resource checks and allowed/blocked connectivity matrix (Web → App `:3000`, App → DB `:5432`, Web → DB `:5432` blocked, and public Web `:80`).
- **Controlled Failure Incident Report:** [docs/incident-report.md](docs/incident-report.md) documents the completed NSG failure drill (removing `Allow-App-To-DB-Inbound` from `nsg-db`, observing the degraded `/api/health` and TCP `5432` timeout, ruling out DB VM and PostgreSQL service faults, restoring the rule from `configs/nsg-rules.json`, and verifying full recovery), backed by screenshots and CLI logs in [screenshots/incident/](screenshots/incident/).

---

## Contributing

All 22 Group 1 contributors must follow the 4-tier Git workflow and Conventional Commits standard documented in [CONTRIBUTING.md](CONTRIBUTING.md).
