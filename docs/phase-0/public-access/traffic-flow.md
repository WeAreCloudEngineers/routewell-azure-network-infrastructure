# RouteWell — Traffic Flow and Architecture

**Project:** Multi-Tier VNet Architecture with Access Control (Group 1)
**Phase:** Phase 0, Section 2.3 — Public Access Mechanism (Sub-Group 3)
**Task:** Traffic flow and architecture: Internet → Web VM, Web VM → App VM and App VM → DB VM communication, plus the denied Web VM → DB VM path
**Author:** Joshua Ojegbile
**Status:** Proposed design. Nothing in this document has been tested on Azure yet (see Section 8).

---

## 1. Purpose

This document describes how traffic moves through the RouteWell three-tier network. For each permitted path it states:

- which machine **initiates** the connection
- the destination IP address and port
- which **NSG** evaluates the traffic, and in which direction
- how the reply gets back
- what breaks if the path is missing

It also documents the one path that must be **blocked**, Web VM → DB VM, because that is the segmentation problem RouteWell asked us to solve. A contractor's device on a flat network could reach the database.

All addresses, NSG names, ports and priorities in this document come from the merged Section 2.4 diagram components:

- `vm-placement.drawio`
- `nsg-security-design.drawio`
- the VNet and subnet layout diagram

No new values are introduced here.

---

## 2. Architecture reference

| Tier | Subnet | Planned VM private IP | Public IP | Service port | Subnet NSG |
|---|---|---|---|---|---|
| Web | `10.10.0.0/27` | `10.10.0.4` | Standard SKU public IP on the Web VM NIC | TCP 80 (HTTP) | `nsg-web` |
| Application | `10.10.0.64/26` | `10.10.0.68` | None | TCP 3000 | `nsg-app` |
| Database | `10.10.0.32/28` | `10.10.0.36` | None | TCP 5432 (PostgreSQL) | `nsg-db` |

- **VNet:** `10.10.0.0/16`
- **First VM in each subnet:** each planned VM IP is the first address Azure can assign in its subnet. Azure reserves the first four addresses and the last address of every subnet, so `.4`, `.68` and `.36` are the first assignable addresses.
- **Unallocated block:** `10.10.0.48 – 10.10.0.63` is not part of any subnet and carries no traffic.

```mermaid
flowchart LR
    U(["Internet users<br/>(customers / dispatch staff)"])
    PIP["Standard Public IP<br/>(on Web VM NIC)"]

    subgraph VNET["Azure VNet 10.10.0.0/16"]
        subgraph WEB["Web subnet 10.10.0.0/27 · nsg-web"]
            W["Web VM<br/>10.10.0.4<br/>listens TCP 80"]
        end
        subgraph APP["App subnet 10.10.0.64/26 · nsg-app"]
            A["App VM<br/>10.10.0.68<br/>listens TCP 3000"]
        end
        subgraph DB["DB subnet 10.10.0.32/28 · nsg-db"]
            D["DB VM<br/>10.10.0.36<br/>PostgreSQL TCP 5432"]
        end
    end

    U -- "① TCP 80 (allow)" --> PIP --> W
    W -- "② TCP 3000 (allow)" --> A
    A -- "③ TCP 5432 (allow)" --> D
    W -. "✕ TCP 5432 (deny, priority 200)" .-> D
```

The arrows point in the direction the connection is **initiated**. Replies flow back along the same connection and need no arrow of their own (see Section 3.3).

---

## 3. Concepts used in this document

### 3.1 Initiator and responder

Every TCP connection has a client, which sends the first packet (`SYN`), and a server, which listens on a known port. In RouteWell:

| Connection | Client (initiator) | Server (listener) |
|---|---|---|
| ① | Internet user | Web VM on port 80 |
| ② | Web VM | App VM on port 3000 |
| ③ | App VM | DB VM on port 5432 |

The client uses a temporary **source port**, chosen by the operating system (on Linux, by default in the range 32768–60999). The **destination port** is the service port. NSG rules therefore filter on the destination port and leave the source port as `*`.

The direction of initiation never reverses. For example, the DB VM never opens connections to the App VM, and the App VM never opens connections to the Web VM.

### 3.2 How NSGs see each connection

Every NSG in this design is attached to a **subnet**. When traffic crosses from one subnet to another, two NSGs are involved:

- the **source** subnet's NSG checks the traffic as **outbound**
- the **destination** subnet's NSG checks the traffic as **inbound**

Both must allow it. Rules are evaluated in priority order, with lower numbers first, and evaluation stops at the first rule that matches.

Azure adds default rules to every NSG. These defaults affect every path in this design:

| Default rule | Priority | Direction | Effect on RouteWell |
|---|---|---|---|
| `AllowVnetInBound` | 65000 | Inbound | Allows **all** traffic from anywhere in the VNet. On its own, this would let the Web VM reach the DB VM. |
| `AllowAzureLoadBalancerInBound` | 65001 | Inbound | Allows Azure platform health probes. |
| `DenyAllInBound` | 65500 | Inbound | Drops anything not matched above, including unsolicited Internet traffic. |
| `AllowVnetOutBound` | 65000 | Outbound | Lets VMs send traffic to any address in the VNet. |
| `AllowInternetOutBound` | 65001 | Outbound | Lets VMs send traffic to the Internet. |
| `DenyAllOutBound` | 65500 | Outbound | Drops anything not matched above. |

**Why this matters:** placing the tiers in separate subnets does not isolate them. Azure's built-in VNet routing delivers packets between all subnets of `10.10.0.0/16`, and `AllowVnetInBound` accepts them. Isolation exists only because the design adds explicit rules numbered below 65000:

- **Priority 100:** specific allow rules
- **Priority 200:** deny rules

These are the priority bands shown in the merged NSG security diagram.

### 3.3 Stateful filtering (return traffic)

Azure NSGs are **stateful**. Once an NSG allows the first packet of a connection, it automatically allows the reply packets of that same connection. That is why:

- the DB VM's replies to the App VM need no "DB → App" allow rule;
- a missing "App → Web" rule does not break the Web VM's requests. Replies travel back on the connection the Web VM opened.

---

## 4. Permitted traffic paths

### ① Internet → Web VM (TCP 80)

| Field | Value |
|---|---|
| Initiator | Internet user's browser (any public IP address) |
| Destination | Standard public IP of the Web VM → private IP `10.10.0.4` |
| Protocol / port | TCP 80 (HTTP) |
| NSG checks | `nsg-web` **inbound** |
| Rule required | Allow · Source: `Internet` · Destination: Web subnet `10.10.0.0/27` (or `10.10.0.4`) · TCP · Destination port 80 · Priority 100 |

**Step by step:**

1. The user's browser sends a TCP `SYN` to the Web VM's public IP on port 80.
2. The public IP is associated with the Web VM's NIC, so Azure translates the destination to the VM's private address, `10.10.0.4`. The VM's operating system never holds the public IP itself.
3. `nsg-web` evaluates the packet as inbound traffic to `10.10.0.4:80` from source `Internet`. The priority-100 allow rule matches, so the packet is delivered.
4. The web server on the Web VM, listening on port 80, accepts the connection and answers.
5. The reply returns through the same public IP. No extra rule is needed (Section 3.3).

**Why this path is needed:** it is the only way customers reach RouteWell's dispatch website.

**What breaks without it:** a Standard SKU public IP is closed to inbound traffic by default, so traffic falls through to `DenyAllInBound` (65500). The website is unreachable from the Internet and the browser connection times out.

**What this path does *not* open:** the App VM and DB VM have no public IP addresses. No Internet address can reach them, whatever the NSG rules say. Only port 80 is allowed through `nsg-web` from the Internet. All other ports reaching the Web VM's public IP hit `DenyAllInBound`.

---

### ② Web VM → App VM (TCP 3000)

| Field | Value |
|---|---|
| Initiator | Web VM `10.10.0.4` |
| Destination | App VM `10.10.0.68` |
| Protocol / port | TCP 3000 |
| NSG checks | `nsg-web` **outbound**, then `nsg-app` **inbound** |
| Rule required | `nsg-app` inbound · Allow · Source: `10.10.0.0/27` · Destination: `10.10.0.64/26` (or `10.10.0.68`) · TCP · Destination port 3000 · Priority 100 |

**Step by step:**

1. The Web VM receives a user request that needs business logic. In the brief's example, a customer asks for the status of delivery #4821.
2. The Web VM opens a TCP connection from a temporary source port to `10.10.0.68:3000`.
3. Azure's built-in VNet route for `10.10.0.0/16` delivers the packet directly to the App subnet. No gateway or extra routing resource is involved.
4. `nsg-web` outbound: the default `AllowVnetOutBound` (65000) allows it, because the destination is inside the VNet.
5. `nsg-app` inbound: the priority-100 allow rule matches source `10.10.0.0/27`, port 3000. The packet is delivered.
6. The application service answers. The reply returns on the same connection (stateful).

**Why this path is needed:** the web tier only presents pages. The business logic, such as looking up a delivery, runs on the application tier.

**What breaks without it:** with the broad priority-200 intra-VNet deny proposed for `nsg-app` in the integrated architecture, the traffic is dropped. The website loads, but any request that needs data fails, and the Web VM's connection to port 3000 times out. (Without that deny, `AllowVnetInBound` would still admit the traffic. It would also admit *every* other VNet source, which is why the specific allow and the broad deny are designed as a pair.)

**Why the source is restricted to `10.10.0.0/27`:** only the web tier should call the application. The DB subnet and any future subnet are not included, so they cannot reach port 3000.

---

### ③ App VM → DB VM (TCP 5432)

| Field | Value |
|---|---|
| Initiator | App VM `10.10.0.68` |
| Destination | DB VM `10.10.0.36` |
| Protocol / port | TCP 5432 (PostgreSQL) |
| NSG checks | `nsg-app` **outbound**, then `nsg-db` **inbound** |
| Rule required | `nsg-db` inbound · Allow · Source: `10.10.0.64/26` · Destination: `10.10.0.32/28` (or `10.10.0.36`) · TCP · Destination port 5432 · Priority 100 |

**Step by step:**

1. To answer the request for delivery #4821, the App VM needs to query the database.
2. The App VM opens a TCP connection from a temporary source port to `10.10.0.36:5432`.
3. The built-in VNet route delivers the packet to the DB subnet.
4. `nsg-app` outbound: the default `AllowVnetOutBound` allows it.
5. `nsg-db` inbound: the priority-100 allow rule matches source `10.10.0.64/26`, port 5432. The packet is delivered.
6. PostgreSQL returns the query result on the same connection. The App VM builds the response and returns it to the Web VM over connection ②, and the Web VM returns it to the user over connection ①.

**Why this path is needed:** the database holds RouteWell's driver information, customer records, delivery history and dispatch information. The application tier is the only tier that should read or write them.

**What breaks without it:** if `nsg-db` denies intra-VNet traffic at priority 200, as the integrated architecture proposes, the App VM's traffic is dropped. The application cannot read or write data, and every data-backed page fails.

**Why the source is the whole App subnet (`/26`):** the app tier is planned to grow from 20 to 40 hosts. Allowing the subnet means new app VMs can reach the database without an NSG change, while every other subnet stays blocked.

---

## 5. End-to-end request flow

One customer request, "What is the status of delivery #4821?", uses all three permitted paths in sequence:

```mermaid
sequenceDiagram
    autonumber
    participant U as Internet user
    participant W as Web VM 10.10.0.4
    participant A as App VM 10.10.0.68
    participant D as DB VM 10.10.0.36

    U->>W: HTTP request to public IP, TCP 80 (nsg-web inbound: allow, priority 100)
    W->>A: API request, TCP 3000 (nsg-app inbound: allow, priority 100)
    A->>D: SQL query, TCP 5432 (nsg-db inbound: allow, priority 100)
    D-->>A: Query result (stateful reply)
    A-->>W: API response (stateful reply)
    W-->>U: Web page with delivery status (stateful reply)
```

At no point does the user's traffic touch the App VM or DB VM directly. Each tier talks only to the next one.

---

## 6. Denied traffic paths

### ✕ Web VM → DB VM (TCP 5432): must be blocked

| Field | Value |
|---|---|
| Initiator | Web VM `10.10.0.4` |
| Destination | DB VM `10.10.0.36` |
| Protocol / port | TCP 5432 |
| NSG checks | `nsg-web` outbound (allowed by `AllowVnetOutBound`), then `nsg-db` **inbound** |
| Result | **Denied** by the priority-200 deny rule on `nsg-db` |

**What happens:**

1. The Web VM sends a `SYN` to `10.10.0.36:5432`.
2. VNet routing delivers it to the DB subnet. Routing does not block anything.
3. `nsg-db` inbound evaluates the rules in priority order:
   - **100**, allow from `10.10.0.64/26`: no match, because the source `10.10.0.4` is in the Web subnet.
   - **200**, deny: **match**. The packet is dropped silently.
   - **65000**, `AllowVnetInBound`, is never reached.
4. The Web VM gets no reply, and the connection attempt **times out**.

**Why the priority-200 deny is essential:** without it, the packet would fall through to `AllowVnetInBound` (65000) and be **allowed**, because the Web VM is inside the VNet. The Web VM would reach the database directly. That is exactly the flat-network risk RouteWell asked us to remove. If the Web VM is ever compromised, this rule stops the attacker from going straight to customer records.

**Why priority 100 must stay below 200:** the App → DB allow (100) is evaluated before the deny (200). If the numbers were reversed, a broad deny would match the App VM's traffic first and break path ③.

**Expected test result:** a **timeout**, not "connection refused". A refusal would mean the packet reached the DB VM and was only rejected because nothing was listening, which would show that the NSG is not doing its job.

### Other paths that must not work

| Initiator → Destination | Why it fails |
|---|---|
| Internet → App VM / DB VM | They have no public IP, so no Internet route to them exists. |
| Internet → Web VM on any port other than 80 | No allow rule, so `DenyAllInBound` (65500) drops it. |
| DB VM → App VM / Web VM (new connections) | Not required by the design: the DB tier only answers connections. It is blocked only if the broad priority-200 intra-VNet deny rules (proposed in the integrated architecture, to be confirmed in Section 2.2) are applied to `nsg-app` and `nsg-web`. |
| App VM → Web VM (new connections) | Not required by the design. The App VM only replies on connections that the Web VM opened. It is blocked only if the same broad deny is applied to `nsg-web`. |

---

## 7. Summary traffic matrix

| # | Source | Destination | Protocol / port | Decision | Enforced by |
|---|---|---|---|---|---|
| ① | Internet | Web VM `10.10.0.4` (via public IP) | TCP 80 | **Allow** | `nsg-web` inbound, priority 100 |
| ② | Web `10.10.0.0/27` | App VM `10.10.0.68` | TCP 3000 | **Allow** | `nsg-app` inbound, priority 100 |
| ③ | App `10.10.0.64/26` | DB VM `10.10.0.36` | TCP 5432 | **Allow** | `nsg-db` inbound, priority 100 |
| ✕ | Web `10.10.0.0/27` | DB VM `10.10.0.36` | TCP 5432 | **Deny** | `nsg-db` inbound, priority 200 |
| ✕ | Internet | App VM / DB VM | Any | **Deny** | No public IP |
| — | Any reply on an allowed connection | Initiator | — | **Allow** | Stateful NSG |

---

## 8. Verification plan (to run after deployment)

These tests have **not been run yet**. The group has no Azure deployment at this stage. They show how each path in this document will be proven in Week 3, and the results must come from the real deployment.

| Path | Run from | Command (example) | Expected result |
|---|---|---|---|
| ① | Any Internet machine | `curl -I http://<web-public-ip>` | HTTP response from the web server |
| ② | Web VM | `nc -zv 10.10.0.68 3000` | `succeeded` |
| ③ | App VM | `nc -zv 10.10.0.36 5432` | `succeeded` |
| ✕ | Web VM | `nc -zv -w 5 10.10.0.36 5432` | Timeout (no `succeeded`, no `refused`) |
| ✕ | Any Internet machine | Attempt to reach App/DB | No public IP exists to target |

To prove which NSG rule made each decision, use Azure Network Watcher IP flow verify. For example:

```bash
az network watcher test-ip-flow \
  --resource-group <resource-group> --vm <db-vm-name> \
  --direction Inbound --protocol TCP \
  --local 10.10.0.36:5432 --remote 10.10.0.4:50000
```

The expected output for this example is `Access: Deny`, naming the priority-200 rule on `nsg-db`. Replacing the remote address with `10.10.0.68:50000` should return `Access: Allow` with the priority-100 rule.

---

## 9. Dependencies and items owned by other sections

The traffic flows above work only if these conditions hold. They are recorded here so they are not missed. They are **not** decided in this document:

- **Exact NSG rule definitions (Section 2.2):** rule names, and the precise scope of each priority-200 deny, are finalised in the NSG worksheet. The deny can cover the Web subnet only, or all VNet traffic as the integrated architecture proposes. The merged NSG diagram fixes only the Web → DB deny on `nsg-db`. The broad intra-VNet denies on `nsg-app` and `nsg-web` are still a proposal. This document's minimum requirement is that the priority-200 deny on `nsg-db` blocks Web → DB on TCP 5432, and that the priority-100 allow rules are as stated.
- **Services must listen on the private interface:** the App VM's service must listen on `10.10.0.68` (or `0.0.0.0`) port 3000, not only on `127.0.0.1`. PostgreSQL must be configured to accept connections from the App subnet. If not, paths ② and ③ fail with "connection refused" even when the NSGs are correct.
- **Paths not covered here:** administrative access (SSH), DNS, OS update traffic and Azure platform traffic are not part of the three application paths. They must be designed and checked before deployment, especially before any restrictive outbound rule is added.
- **HTTP vs HTTPS:** the project uses HTTP on TCP 80 for the demonstration. Real customer data would require HTTPS/TLS (TCP 443).

## 10. Consistency note

This document uses the addressing in the merged Section 2.4 diagrams: Web `10.10.0.0/27`, App `10.10.0.64/26`, DB `10.10.0.32/28`. Two files on the Section 2.1 branch currently disagree with it:

- `cidr/cidr-plan.md` lists App as `10.10.0.32/26` and DB as `10.10.0.64/28`. Its assignable-IP columns match the diagrams, so the two CIDR values appear to be swapped. `10.10.0.32/26` is also not a valid subnet boundary.
- `cidr/calculations.md` uses a different layout (`10.10.0.0/27`, `10.10.1.0/26`, `10.10.2.0/28`).

Section 2.1 should confirm the final plan. If it changes, the IP addresses in this document must be updated to match.
