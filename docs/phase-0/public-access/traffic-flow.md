# RouteWell — Traffic Flow and Architecture

| | |
|---|---|
| **Project** | Multi-Tier VNet Architecture with Access Control (Group 1) |
| **Phase** | Phase 0, Section 2.3 — Public Access Mechanism (Sub-Group 3) |
| **Task** | Traffic flow and architecture: Internet → Web VM, Web VM → App VM, App VM → DB VM |
| **Author** | Joshua Ojegbile |
| **Status** | Proposed design. Not yet tested on Azure (see Section 8). Some "block" rules still need to be confirmed by Section 2.2 (see Section 9). |
| **Formats** | This Markdown file is the **main copy**. `traffic-flow.pdf` is made from it. Whenever this file changes, the PDF must be made again so that both say the same thing. |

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

**What stays closed:** only door 80 is open from the internet. Every other door is blocked, and the App VM and DB VM cannot be reached from the internet at all. Section 8.3 explains how we will check this.

> **Demo safety rule:** door 80 (HTTP) sends everything as **plain text**. Anyone between the customer and the Web VM could read it. So the demo must use **made-up test data only**. It must **never** send real customer data, driver details, passwords, login details, API keys or any other private information. The demo database must also hold test data only. Real data must wait for HTTPS (door 443), which encrypts (scrambles) every message.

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

**Why only the Web subnet:** only the website should talk to the app. Other subnets, such as the database, must not be able to call it. **Note:** this is only fully true once Section 2.2 approves the "block others" rule 200 on `nsg-app`. Until then, Azure's built-in rule 65000 still lets the DB subnet in.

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

**However, a timeout on its own does not prove that the guard blocked it.** A timeout only means no reply came back. Other things can cause that too, such as the DB VM being switched off. So we also use an Azure tool called **IP flow verify**, which tells us which rule made the decision. Section 8.2 explains this.

### Other conversations that must not work

| Who tries → Where | Why it fails |
|---|---|
| Internet → App VM or DB VM | They have no public address, and nothing (such as a load balancer, or the Web VM itself) passes internet traffic on to them. Section 8.3 shows how we check this. |
| Internet → Web VM on any door except 80 | No rule allows it, so `DenyAllInBound` (65500) blocks it. |
| DB VM → App VM or Web VM (starting a new conversation) | The database only answers; it never starts conversations. This is blocked only if the "block others" rule 200 proposed for `nsg-app` and `nsg-web` is approved by Section 2.2. |
| App VM → Web VM (starting a new conversation) | Not needed. The App VM only replies to the Web VM. Blocked only if the same rule 200 is applied to `nsg-web`. |

---

## 7. Summary table

| # | From | To | Door | Decision | Who enforces it | Status |
|---|---|---|---|---|---|---|
| ① | Internet | Web VM `10.10.0.4` (via public IP) | 80 | **Allow** | `nsg-web`, rule 100 | Agreed (team's 2.4 diagrams) |
| ② | Web subnet `10.10.0.0/27` | App VM `10.10.0.68` | 3000 | **Allow** | `nsg-app`, rule 100 | Agreed (team's 2.4 diagrams) |
| ③ | App subnet `10.10.0.64/26` | DB VM `10.10.0.36` | 5432 | **Allow** | `nsg-db`, rule 100 | Agreed (team's 2.4 diagrams) |
| ✕ | Web subnet `10.10.0.0/27` | DB VM `10.10.0.36` | 5432 | **Deny** | `nsg-db`, rule 200 | Agreed (team's 2.4 NSG diagram) |
| ✕ | Any other computer in the network | App VM / Web VM | Any | **Deny** | `nsg-app` / `nsg-web`, rule 200 | **Not yet agreed:** waiting for Section 2.2 |
| ✕ | Internet | App VM or DB VM | Any | **Deny** | No public address, and nothing passes traffic on to them | To be checked after deployment (Section 8.3) |
| — | Any reply to an allowed request | The sender | — | **Allow** | Automatic (stateful) | Built into Azure |

Section 2.2 will decide the final rule names and exactly what each rule 200 blocks. Nothing in this table has been tested on Azure yet.

---

## 8. How we will prove it (after deployment)

> **These tests have not been run yet.** There is no Azure deployment at this stage. The real results and screenshots must come from the live system in Week 3.

We will prove the design in two ways:

1. **Try it:** send real test messages between the computers and see what happens (Section 8.1).
2. **Ask Azure:** check Azure's own records to see which rule made each decision, and make sure there is no hidden way in (Sections 8.2 and 8.3).

A check only **passes** when both ways give the same answer.

### 8.1 Try it: connection tests

| Check | Run from | Command | We expect |
|---|---|---|---|
| ① Website works | Any laptop | `curl -I http://<web-public-ip>` | A reply from the web server |
| ② Web reaches App | Web VM | `nc -zv 10.10.0.68 3000` | `succeeded` |
| ③ App reaches DB | App VM | `nc -zv 10.10.0.36 5432` | `succeeded` |
| ✕ Web cannot reach DB | Web VM | `nc -zv -w 5 10.10.0.36 5432` | **Timeout** (not "succeeded", not "refused"), confirmed by IP flow verify (Section 8.2) |
| ✕ Internet cannot reach App/DB | Azure commands and any laptop | See Section 8.3 | No public address, and no other way in |

**Do test ③ before the ✕ test.** Both tests use the same DB VM and the same door 5432. If test ③ works, we know the DB VM is switched on and the database is running. So if the Web VM's attempt then times out, we know the cause is not a broken database.

### 8.2 Why a timeout is not enough on its own

A timeout only tells us that **no reply came back**. It does not tell us **why**. There are several possible reasons:

| Possible reason | What it means |
|---|---|
| The guard `nsg-db` blocked it | This is what we want to prove. |
| The DB VM is switched off or still starting | Nobody was there to answer. |
| A firewall inside the DB VM dropped it | The VM's own firewall software (for example `ufw`) blocked it, not the NSG. |
| The address was typed wrong | The message went to the wrong place. |

So a timeout alone could be the right result for the wrong reason. To be sure, we also ask Azure.

**Ask Azure which rule decided: IP flow verify**

Azure Network Watcher has a tool called **IP flow verify**. We describe a message to it (from where, to where, and which door), and it tells us:

- whether the message would be **allowed** or **denied**; and
- **the name of the rule** that made the decision.

For example, to ask *"Would a message from the Web VM to the DB VM on door 5432 be let in?"*:

```bash
az network watcher test-ip-flow \
  --resource-group <resource-group> --vm <db-vm-name> \
  --direction Inbound --protocol TCP \
  --local 10.10.0.36:5432 --remote 10.10.0.4:50000
```

- `--vm` is the computer **receiving** the message (here, the DB VM).
- `--local` is that computer's address and door.
- `--remote` is the sender's address. The number after the colon (50000) is only a sample door on the sender's side. Any number works.

We run it once for each conversation:

| Conversation | Receiving VM | The message we describe | Azure should answer |
|---|---|---|---|
| ① Internet → Web | Web VM | From any internet address (e.g. `203.0.113.10`) to `10.10.0.4`, door 80 | **Allow**, rule 100 on `nsg-web` |
| ② Web → App | App VM | From `10.10.0.4` to `10.10.0.68`, door 3000 | **Allow**, rule 100 on `nsg-app` |
| ③ App → DB | DB VM | From `10.10.0.68` to `10.10.0.36`, door 5432 | **Allow**, rule 100 on `nsg-db` |
| ✕ Web → DB | DB VM | From `10.10.0.4` to `10.10.0.36`, door 5432 | **Deny**, rule 200 on `nsg-db` |

**Show the guard's full list of rules.** We will also save the list of rules that Azure is really using for each VM:

```bash
az network nic list-effective-nsg --resource-group <resource-group> --name <db-vm-nic-name>
```

This proves that rules 100 and 200 really exist, with the right numbers, and that nothing else was added by mistake.

**Putting it together.** Each tool shows a different part of the picture:

| Tool | What it shows | What it cannot show |
|---|---|---|
| `nc` / `curl` (Section 8.1) | What really happens to a real message | **Why** a message failed |
| IP flow verify | **Which guard rule** allows or blocks a message | Whether the program is running, or whether a firewall inside the VM is blocking |

We can only say *"the NSG blocked Web → DB"* when all three of these are true:

1. The Web VM's attempt **times out**.
2. IP flow verify says **Deny, rule 200 on `nsg-db`**.
3. The App VM **can** reach the DB VM on the same door 5432.

*Note: IP flow verify only works when Network Watcher is turned on in the Azure region and the VM is running.*

### 8.3 Proving the internet cannot reach the App VM or DB VM

The App VM and DB VM have **no public address**, so there is nothing to type into a laptop to test them. Instead, we prove two things:

- **A.** The App VM and DB VM really have no public address.
- **B.** Nothing that **does** have a public address passes internet traffic on to them.

**Why B matters:** a computer with no public address can still be reached if something in front of it passes traffic on. For example, a load balancer, a gateway, or the Web VM itself could be set up to do this. In the office picture: the back office has no outside door, but we must also check that reception is not quietly letting visitors through.

**A. No public address on the App VM or DB VM**

**Check 1:** list every public address in our resource group.

```bash
az network public-ip list -g <resource-group> --query "[].{name:name, ip:ipAddress, attachedTo:ipConfiguration.id}" -o table
```

We expect **exactly one** public address, attached to the Web VM's network card.

**Check 2:** show the addresses of every VM.

```bash
az vm list-ip-addresses -g <resource-group> -o table
```

We expect only the Web VM to have a public address. The App VM and DB VM should show private addresses only.

**B. Nothing passes internet traffic on to them**

**Check 3:** make sure there is no load balancer or application gateway. These Azure services sit in front of VMs and pass internet traffic to them.

```bash
az network lb list -g <resource-group> -o table
az network application-gateway list -g <resource-group> -o table
```

We expect both lists to be **empty**.

**Check 4:** list everything in the resource group, to make sure no other way in (such as Azure Firewall or Azure Front Door) has been added.

```bash
az resource list -g <resource-group> --query "[].{name:name, type:type}" -o table
```

We expect only the VNet, the three NSGs, the network cards, the three VMs, their disks and the one public IP.

**Check 5:** make sure the Web VM does not pass messages on. Run these on the Web VM:

```bash
sysctl net.ipv4.ip_forward
sudo iptables -t nat -L -n
```

- The first command should show `net.ipv4.ip_forward = 0`. This means the Web VM is **not** acting as a router.
- The second command should show **no** `DNAT` lines. A `DNAT` line would mean "send messages that arrive here on to another computer".

**Check 6:** make sure the web server only talks to the App VM. Run this on the Web VM:

```bash
grep -rn proxy_pass /etc/nginx/
```

`proxy_pass` is the setting that tells the web server (Nginx) where to send requests it cannot answer by itself. We expect it to point **only** at the App VM, `10.10.0.68:3000` (conversation ②), and **never** at the database door 5432. If a different web server is used, we check its matching setting.

**Check 7:** try the App and DB doors on the public address. Run these from any laptop:

```bash
nc -zv -w 5 <web-public-ip> 3000
nc -zv -w 5 <web-public-ip> 5432
```

Both should **time out**, because `nsg-web` only lets in door 80.

**Result:** if all seven checks pass, the only way in from the internet is door 80 on the Web VM. The App VM and DB VM can only be reached through conversations ② and ③.

---

## 9. Things other teams must confirm

This design only works if the following points are handled. They are **not** decided in this document.

| Item | Owner | What is needed |
|---|---|---|
| Final NSG rules | Section 2.2 (NSG) | Confirm rule names and exactly what each rule 200 blocks. The merged NSG diagram only fixes the **Web → DB block** on `nsg-db`. The wider "block others" rules on `nsg-app` and `nsg-web` are still a proposal. Section 2.2's current draft (`security-access-control.md`) also suggests HTTPS (door 443) as the main website door, and SSH (door 22) for admin login from one approved address. If Section 2.2 makes these final, this document must be updated to match. |
| Programs must listen on the right address | Deployment team | The App program must accept connections on `10.10.0.68` (or `0.0.0.0`), not only `127.0.0.1`. PostgreSQL must accept connections from the App subnet. Otherwise ② and ③ fail with "connection refused", even if the NSGs are correct. |
| Admin login, DNS, software updates | Deployment team / Section 2.2 | These are not part of the three customer conversations, but they must be planned before any extra outgoing blocks are added. |
| HTTPS | Future work | We use HTTP (door 80) for the demo only. Because HTTP is plain text, the demo must use **made-up test data only** (see the Demo safety rule in Section 4). Real customer data needs HTTPS (door 443). |

---

## 10. Note on addresses

This document uses the addresses in the team's **merged Section 2.4 diagrams**:

- Web `10.10.0.0/27`
- App `10.10.0.64/26`
- DB `10.10.0.32/28`

> **Consolidation Update (Resolved):** Both `docs/phase-0/cidr/cidr-plan.md` (and `cidr-plan.pdf`) and `docs/phase-0/cidr/calculations.md` have now been aligned to these exact canonical CIDRs (`Web: 10.10.0.0/27`, `App: 10.10.0.64/26`, `DB: 10.10.0.32/28`), and the full 11-rule Section 2.2 NSG matrix (including priority `200` VNet deny rules on `nsg-web`, `nsg-app`, and `nsg-db`) is finalized in `docs/phase-0/nsg/nsg-rules.md` and `docs/phase-0-design.md`.

---

## In one sentence

> **Customers can only reach the website, the website can reach the app but not the database, and only the app can reach the database. NSG rules make this happen, because Azure lets everything inside the network talk by default.**

**What this depends on:**

- The **Web → DB block** (rule 200 on `nsg-db`) is agreed in the team's merged NSG diagram.
- The rules that block all other network traffic on `nsg-app` and `nsg-web` are **not yet agreed**. Section 2.2 must confirm them. Until then, Azure's built-in rule 65000 still allows some extra paths, for example DB VM → App VM.
- Nothing has been tested on Azure yet. The design is only proven when every check in Section 8 passes.
