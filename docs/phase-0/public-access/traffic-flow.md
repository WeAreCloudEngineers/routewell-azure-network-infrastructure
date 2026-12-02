# RouteWell — Traffic Flow and Architecture

| | |
|---|---|
| **Project** | Multi-Tier VNet Architecture with Access Control (Group 1) |
| **Phase** | Phase 0, Section 2.3 — Public Access Mechanism (Sub-Group 3) |
| **Task** | Traffic flow and architecture: Internet → Web VM, Web VM → App VM, App VM → DB VM |
| **Author** | Joshua Ojegbile |
| **Status** | Proposed design. Not yet tested on Azure (see Section 8). |

---

## 1. Purpose

This document explains **who is allowed to talk to whom** in the RouteWell network, and **how** each conversation happens.

It covers:

- the three conversations that **must work**;
- the one conversation that **must be blocked**;
- how we will **prove** all of this after deployment.

**Why this matters:** RouteWell almost leaked customer data because every computer was on one big network and could reach everything else. This design fixes that.

---

## 2. The three computers

RouteWell's system runs on three Linux virtual machines (VMs). Each one has one job.

| Computer | Job | Subnet | Private address | Door (port) | Security guard (NSG) |
|---|---|---|---|---|---|
| **Web VM** | Shows the website to customers | `10.10.0.0/27` | `10.10.0.4` | 80 (HTTP) | `nsg-web` |
| **App VM** | Does the work, e.g. finds a delivery | `10.10.0.64/26` | `10.10.0.68` | 3000 | `nsg-app` |
| **DB VM** | Stores the sensitive data (PostgreSQL) | `10.10.0.32/28` | `10.10.0.36` | 5432 | `nsg-db` |

- All three are inside one Azure network (VNet): `10.10.0.0/16`.
- Only the **Web VM** has a **public address** (an Azure Standard Public IP), so only it can be reached from the internet.
- The **App VM** and **DB VM** have **no public address**. Nobody on the internet can find them.
- These values come from the team's merged Section 2.4 diagrams. Nothing new is invented here.

### Simple picture: an office building

| Computer | Like… | Who may enter |
|---|---|---|
| Web VM | The **reception desk** | Anyone from outside |
| App VM | The **back office** | Only reception |
| DB VM | The **safe room** | Only the back office |

Each room has a **security guard at the door**. In Azure, the guard is a **Network Security Group (NSG)**. The guard checks every visitor against a list of rules and decides **allow** or **deny**.

```mermaid
flowchart LR
    U(["Customers on the internet"])
    PIP["Public IP<br/>(Web VM only)"]

    subgraph VNET["Azure VNet 10.10.0.0/16"]
        subgraph WEB["Web subnet 10.10.0.0/27 · nsg-web"]
            W["Web VM<br/>10.10.0.4<br/>door 80"]
        end
        subgraph APP["App subnet 10.10.0.64/26 · nsg-app"]
            A["App VM<br/>10.10.0.68<br/>door 3000"]
        end
        subgraph DB["DB subnet 10.10.0.32/28 · nsg-db"]
            D["DB VM<br/>10.10.0.36<br/>door 5432"]
        end
    end

    U -- "① door 80 — ALLOW" --> PIP --> W
    W -- "② door 3000 — ALLOW" --> A
    A -- "③ door 5432 — ALLOW" --> D
    W -. "✕ door 5432 — DENY (rule 200)" .-> D
```

Each arrow points from the computer that **starts** the conversation to the one that **answers**.

---

## 3. Five basic ideas

You only need these five ideas to understand the rest of the document.

**1. Doors (ports).**
One computer can run many programs. The **address** gets a message to the right computer, and the **port** gets it to the right program. For example, the database listens at door 5432.

**2. Two guards check each message.**
When a message goes from one room to another, it passes **two guards**: the guard of the room it **leaves** (outbound check) and the guard of the room it **enters** (inbound check). Both must say yes.

**3. Guards read rules from the lowest number up.**
Rule 100 is checked before rule 200, and the **first rule that matches wins**. In this design:

| Rule number | Meaning |
|---|---|
| **100** | Specific "allow" rules, e.g. "let the App VM into the database" |
| **200** | "Block" rules, e.g. "do not let the Web VM into the database" |

**4. Azure allows everything inside the network by default.**
Every guard starts with built-in Azure rules:

| Built-in rule | Number | What it does |
|---|---|---|
| `AllowVnetInBound` | 65000 | Lets in **anyone from inside the network** |
| `AllowAzureLoadBalancerInBound` | 65001 | Lets in Azure's own health checks |
| `DenyAllInBound` | 65500 | Blocks everything else coming in, e.g. strangers from the internet |
| `AllowVnetOutBound` | 65000 | Lets a computer send to anyone inside the network |
| `AllowInternetOutBound` | 65001 | Lets a computer send to the internet |
| `DenyAllOutBound` | 65500 | Blocks everything else going out |

> **Key point:** putting computers in separate subnets does **not** keep them apart. Without our own rules, rule 65000 would let the Web VM reach the database. **Only our rules (100 and 200) create the separation.**

**5. Replies are automatic.**
If a guard lets a question in, the **answer is allowed back out** automatically. We never need a rule for replies. This is called **stateful** filtering.

---

## 4. The three allowed conversations

### ① Customer → Web VM (door 80)

| | |
|---|---|
| **Who starts it** | A customer's web browser on the internet |
| **Where it goes** | The Web VM's public address, which Azure passes to `10.10.0.4` |
| **Door** | 80 (HTTP) |
| **Guard that checks it** | `nsg-web` (incoming) |
| **Rule needed** | Rule 100: **allow** from `Internet` to the Web subnet on door 80 |

**What happens, step by step**

1. The customer opens the RouteWell website.
2. The request arrives at the Web VM's public address on door 80.
3. Azure passes it to the Web VM's private address, `10.10.0.4`. The public address belongs to the VM's network card in Azure; the VM itself only knows its private address.
4. The guard `nsg-web` sees "door 80 from the internet", matches rule 100, and lets it in.
5. The web server sends the page back. The reply is allowed automatically.

**Why we need it:** it is the only way customers can reach the website.

**If this rule is missing:** an Azure Standard Public IP is closed by default, so the request hits `DenyAllInBound` and the website cannot be reached.

**What stays closed:** only door 80 is open from the internet. Every other door is blocked, and the App VM and DB VM cannot be reached from the internet at all.

---

### ② Web VM → App VM (door 3000)

| | |
|---|---|
| **Who starts it** | Web VM `10.10.0.4` |
| **Where it goes** | App VM `10.10.0.68` |
| **Door** | 3000 |
| **Guards that check it** | `nsg-web` (outgoing), then `nsg-app` (incoming) |
| **Rule needed** | On `nsg-app`, rule 100: **allow** from the Web subnet `10.10.0.0/27` on door 3000 |

**What happens, step by step**

1. A customer asks: *"What is the status of delivery #4821?"*
2. The Web VM cannot answer by itself, so it asks the App VM on door 3000.
3. Azure's network carries the message straight to the App subnet. No extra router is needed.
4. `nsg-web` lets it out (built-in rule 65000 allows sending inside the network).
5. `nsg-app` sees "from the Web subnet, door 3000", matches rule 100, and lets it in.
6. The App VM sends its answer back. The reply is allowed automatically.

**Why we need it:** the website only shows pages. The real work happens on the App VM.

**If this rule is missing:** with the "block others" rule 200 that the team has proposed for `nsg-app`, the request is blocked. The website opens, but anything that needs data fails.

**Why only the Web subnet:** only the website should talk to the app. Other subnets, such as the database, must not be able to call it.

---

### ③ App VM → DB VM (door 5432)

| | |
|---|---|
| **Who starts it** | App VM `10.10.0.68` |
| **Where it goes** | DB VM `10.10.0.36` |
| **Door** | 5432 (PostgreSQL) |
| **Guards that check it** | `nsg-app` (outgoing), then `nsg-db` (incoming) |
| **Rule needed** | On `nsg-db`, rule 100: **allow** from the App subnet `10.10.0.64/26` on door 5432 |

**What happens, step by step**

1. To find delivery #4821, the App VM must look in the database.
2. The App VM asks the DB VM on door 5432.
3. Azure's network carries the message to the DB subnet.
4. `nsg-app` lets it out (built-in rule 65000).
5. `nsg-db` sees "from the App subnet, door 5432", matches rule 100, and lets it in.
6. The database sends the result back. The App VM passes the answer to the Web VM, and the Web VM shows it to the customer.

**Why we need it:** the database holds driver details, customer records, delivery history and dispatch information. Only the App VM should read or change it.

**If this rule is missing:** with a "block" rule 200 on `nsg-db` covering the App subnet, the App VM cannot reach the data and every data page fails.

**Why the whole App subnet:** the app tier will grow from 20 to 40 computers. Allowing the whole App subnet means new app computers work without changing the rule, while every other subnet stays blocked.

---

## 5. One full customer request

This shows a single request using all three conversations, one after another:

```mermaid
sequenceDiagram
    autonumber
    participant U as Customer
    participant W as Web VM 10.10.0.4
    participant A as App VM 10.10.0.68
    participant D as DB VM 10.10.0.36

    U->>W: Open website, door 80 (nsg-web allows, rule 100)
    W->>A: Ask about delivery 4821, door 3000 (nsg-app allows, rule 100)
    A->>D: Look up delivery 4821, door 5432 (nsg-db allows, rule 100)
    D-->>A: Delivery details (automatic reply)
    A-->>W: Answer (automatic reply)
    W-->>U: Page showing delivery status (automatic reply)
```

The customer **never** talks to the App VM or the DB VM directly. Each computer only talks to the next one in line.

---

## 6. The blocked conversation

### ✕ Web VM → DB VM (door 5432): must never work

| | |
|---|---|
| **Who tries** | Web VM `10.10.0.4` |
| **Where it tries to go** | DB VM `10.10.0.36`, door 5432 |
| **Result** | **Blocked** by rule 200 on `nsg-db` |

**What happens, step by step**

1. The Web VM tries to reach the database on door 5432.
2. Azure's network carries the message to the DB subnet. The network itself does not block anything.
3. The guard `nsg-db` reads its rules in order:
   - **Rule 100** (allow the App subnet): no match, because the message comes from the Web subnet.
   - **Rule 200** (block): **match**. The message is thrown away without any reply.
   - **Rule 65000** (allow everyone inside): never reached.
4. The Web VM hears nothing back and the attempt **times out**.

**Why rule 200 is so important:** without it, the message would reach rule 65000 and be **allowed**, and the Web VM could go straight to customer data. This is exactly the problem RouteWell asked us to fix. If a hacker ever takes over the Web VM, this rule stops them from reaching the database.

**Why the numbers must be 100 then 200:** the "allow App" rule must be read **before** the "block" rule. If the numbers were swapped, the block could catch the App VM too and break conversation ③.

**What a correct test looks like:** the attempt should **time out** (silence). If it says **"connection refused"**, the message reached the database computer, which means the guard is **not** working.

### Other conversations that must not work

| Who tries → Where | Why it fails |
|---|---|
| Internet → App VM or DB VM | They have no public address, so there is no way in from the internet. |
| Internet → Web VM on any door except 80 | No rule allows it, so `DenyAllInBound` (65500) blocks it. |
| DB VM → App VM or Web VM (starting a new conversation) | The database only answers; it never starts conversations. This is blocked only if the "block others" rule 200 proposed for `nsg-app` and `nsg-web` is approved by Section 2.2. |
| App VM → Web VM (starting a new conversation) | Not needed. The App VM only replies to the Web VM. Blocked only if the same rule 200 is applied to `nsg-web`. |

---

## 7. Summary table

| # | From | To | Door | Decision | Who enforces it |
|---|---|---|---|---|---|
| ① | Internet | Web VM `10.10.0.4` (via public IP) | 80 | **Allow** | `nsg-web`, rule 100 |
| ② | Web subnet `10.10.0.0/27` | App VM `10.10.0.68` | 3000 | **Allow** | `nsg-app`, rule 100 |
| ③ | App subnet `10.10.0.64/26` | DB VM `10.10.0.36` | 5432 | **Allow** | `nsg-db`, rule 100 |
| ✕ | Web subnet `10.10.0.0/27` | DB VM `10.10.0.36` | 5432 | **Deny** | `nsg-db`, rule 200 |
| ✕ | Internet | App VM or DB VM | Any | **Deny** | No public address |
| — | Any reply to an allowed request | The sender | — | **Allow** | Automatic (stateful) |

---

## 8. How we will prove it (after deployment)

> **These tests have not been run yet.** There is no Azure deployment at this stage. The real results and screenshots must come from the live system in Week 3.

| Check | Run from | Command | We expect |
|---|---|---|---|
| ① Website works | Any laptop | `curl -I http://<web-public-ip>` | A reply from the web server |
| ② Web reaches App | Web VM | `nc -zv 10.10.0.68 3000` | `succeeded` |
| ③ App reaches DB | App VM | `nc -zv 10.10.0.36 5432` | `succeeded` |
| ✕ Web cannot reach DB | Web VM | `nc -zv -w 5 10.10.0.36 5432` | **Timeout** (not "succeeded", not "refused") |
| ✕ Internet cannot reach App/DB | Any laptop | Try to connect | Fails: they have no public address |

To show **which rule** made each decision, we will use Azure Network Watcher's **IP flow verify**:

```bash
az network watcher test-ip-flow \
  --resource-group <resource-group> --vm <db-vm-name> \
  --direction Inbound --protocol TCP \
  --local 10.10.0.36:5432 --remote 10.10.0.4:50000
```

- From the **Web VM** (`10.10.0.4`): we expect **Deny**, by rule 200 on `nsg-db`.
- From the **App VM** (`10.10.0.68`): we expect **Allow**, by rule 100 on `nsg-db`.

---

## 9. Things other teams must confirm

This design only works if the following points are handled. They are **not** decided in this document.

| Item | Owner | What is needed |
|---|---|---|
| Final NSG rules | Section 2.2 (NSG) | Confirm rule names and exactly what each rule 200 blocks. The merged NSG diagram only fixes the **Web → DB block** on `nsg-db`. The wider "block others" rules on `nsg-app` and `nsg-web` are still a proposal. |
| Programs must listen on the right address | Deployment team | The App program must accept connections on `10.10.0.68` (or `0.0.0.0`), not only `127.0.0.1`. PostgreSQL must accept connections from the App subnet. Otherwise ② and ③ fail with "connection refused", even if the NSGs are correct. |
| Admin login, DNS, software updates | Deployment team / Section 2.2 | These are not part of the three customer conversations, but they must be planned before any extra outgoing blocks are added. |
| HTTPS | Future work | We use HTTP (door 80) for the demo. Real customer data would need HTTPS (door 443). |

---

## 10. Note on addresses

This document uses the addresses in the team's **merged Section 2.4 diagrams**:

- Web `10.10.0.0/27`
- App `10.10.0.64/26`
- DB `10.10.0.32/28`

Two files on the Section 2.1 (CIDR) branch currently disagree with these:

- `cidr/cidr-plan.md` lists App as `10.10.0.32/26` and DB as `10.10.0.64/28`. These look swapped, and `10.10.0.32/26` is not a valid subnet start.
- `cidr/calculations.md` uses a different layout (`10.10.0.0/27`, `10.10.1.0/26`, `10.10.2.0/28`).

If Section 2.1 chooses different addresses, the addresses in this document must be updated to match.

---

## In one sentence

> **Customers can only reach the website, the website can only reach the app, and only the app can reach the database — and NSG rules make this happen, because Azure lets everything inside the network talk by default.**
