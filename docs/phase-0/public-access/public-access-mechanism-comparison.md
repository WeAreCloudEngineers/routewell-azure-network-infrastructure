# RouteWell Public Access Mechanism Comparison

**Project:** RouteWell Azure Network Infrastructure  
**Phase:** 0 — Design and Planning  
**Section:** 2.3 — Public Access Mechanism  
**Status:** Proposed comparison for SG3 review; no mechanism has been approved by the team.

## 1. Purpose

This document compares three Azure services that could provide or support public access to RouteWell: Azure Application Gateway with Web Application Firewall (WAF), Azure Load Balancer, and Azure Front Door with WAF.

The objective is to identify a suitable way for internet users to reach the public-facing Web Tier while keeping the Application and Database Tiers private. This comparison is a design recommendation, not confirmation of a final team decision.

## 2. Options at a glance

| Evaluation area | Application Gateway WAF_v2 | Azure Load Balancer (Standard) | Azure Front Door with WAF |
|---|---|---|---|
| Main function | Regional Layer 7 application delivery | Layer 4 network load balancing | Global Layer 7 application delivery |
| Traffic types | HTTP/HTTPS | TCP/UDP | HTTP/HTTPS |
| Routing capability | Host- and path-based routing | Network-level rules; no URL/path routing | Host- and path-based routing |
| TLS handling | Supports TLS termination and end-to-end TLS | Does not terminate TLS | Supports TLS termination at the edge and secure origin connections |
| Web Application Firewall | WAF available with WAF_v2 | No built-in WAF | WAF available |
| Geographic scope | Regional | Regional | Global edge network |
| Backend connectivity | Can route to private IP addresses in a virtual network | Can distribute traffic to supported backend resources | Supports public origins; Premium supports Private Link to supported origins |
| CDN/caching | Not its primary purpose | No | Integrated caching/CDN capabilities |
| Typical fit | Public web application hosted in one Azure region | TCP/UDP workloads needing distribution and health probes | Globally distributed web applications and multi-region origins |

## 3. Detailed assessment

### Option A — Azure Application Gateway WAF_v2

Application Gateway is a regional Layer 7 web traffic load balancer. It can receive HTTP/HTTPS requests, inspect web traffic, terminate TLS, and route requests to backend targets using host names or URL paths. The WAF_v2 SKU adds Web Application Firewall capabilities to help protect web applications against common web exploits.

**Advantages**
- Provides a clear HTTP/HTTPS entry point for a regional web application.
- Supports host- and path-based routing.
- Supports TLS termination and end-to-end TLS to backend targets.
- WAF adds an application-layer security control.
- Can forward traffic to Web Tier instances using private IP addresses in the virtual network.

**Limitations and considerations**
- It is a regional service and does not, by itself, provide global user routing.
- It requires a dedicated subnet in the virtual network.
- The WAF policy, listeners, certificates, backend pools, health probes, and routing rules must be configured and maintained.
- WAF can add cost and requires tuning and monitoring to manage false positives and security events.

**RouteWell fit:** A strong candidate if the initial RouteWell deployment is in one Azure region and the team wants a managed HTTP/HTTPS gateway with WAF protection in front of the Web Tier.

### Option B — Azure Load Balancer (Standard)

Azure Load Balancer operates at Layer 4 and distributes TCP or UDP traffic across backend resources. It uses rules and health probes to direct network connections to healthy instances.

**Advantages**
- Suitable for distributing TCP/UDP traffic.
- Supports health probes and high availability across backend instances.
- Useful for network-level load balancing where HTTP-aware routing is not required.

**Limitations and considerations**
- It does not inspect HTTP requests or route based on host names or URL paths.
- It does not provide TLS termination or a built-in Web Application Firewall.
- Additional services and controls would be needed to provide the web-specific inspection and protection expected for a public-facing application.

**RouteWell fit:** Useful if RouteWell needs Layer 4 traffic distribution, but less suitable as the only public web entry and security service for an HTTP/HTTPS application.

### Option C — Azure Front Door with WAF

Azure Front Door is a global Layer 7 application delivery service. It provides a global entry point for web traffic and can route requests to origins based on routing configuration and origin health. It also supports WAF and content delivery capabilities. Azure Front Door Premium supports Private Link connectivity to supported origins.

**Advantages**
- Provides a global entry point for users in different geographic locations.
- Supports HTTP/HTTPS routing, including host- and path-based routing.
- WAF can help protect public web applications.
- Supports global routing and failover across multiple origins.
- Includes content delivery and caching capabilities.
- Premium can use Private Link for supported origins, reducing the need to expose those origins publicly.

**Limitations and considerations**
- May be more complex and costly than necessary for a single-region academic or initial deployment.
- Some private-origin connectivity capabilities require the Premium tier and supported origin configurations.
- The team must configure origin access carefully so users cannot bypass Front Door and reach an origin through an unintended public route.

**RouteWell fit:** A strong candidate if the project requires global user access, multiple regional origins, global failover, or CDN capabilities. It may be more than the initial single-region design requires.

## 4. Proposed RouteWell traffic flow

If Application Gateway WAF_v2 is selected, the proposed request flow would be:

1. An internet user connects to the public frontend of Application Gateway over HTTPS (TCP 443).
2. Application Gateway applies its listener, routing, TLS, and WAF policies.
3. It forwards permitted requests to the Web Tier using the Web VM or Web service's private backend address.
4. The Web Tier communicates with the Application Tier over only the application port approved by the project team.
5. The Application Tier communicates with the Database Tier over only the database port approved by the project team.
6. The Database Tier does not accept direct connections from the internet or Web Tier.

The Web, Application, and Database workloads should not receive unnecessary public IP addresses. In particular, the Application and Database VMs should remain private. Network Security Groups should restrict east-west traffic to the minimum required source, destination, protocol, and port.

**Ports must be confirmed with the application and database design.** TCP 443 is the proposed public HTTPS port. Do not treat example backend ports such as 8080 or 5432 as confirmed RouteWell requirements until SG2 and the application/database owners verify them.

## 5. Recommendation for SG3 discussion

Based on the currently described three-tier architecture and the assumption that the initial deployment is regional, **Azure Application Gateway WAF_v2 is the leading option for SG3 to evaluate**.

The reasons are:
- RouteWell needs an HTTP/HTTPS entry point for its public-facing Web Tier.
- Application Gateway provides Layer 7 routing and WAF capabilities suited to web traffic.
- It can route permitted requests to private backend addresses.
- It avoids introducing global delivery features that may not be needed for an initial single-region deployment.

This is a provisional recommendation only. If RouteWell is expected to serve users globally or deploy origins in multiple regions, SG3 should evaluate Azure Front Door with WAF more seriously. If the requirement is only TCP/UDP distribution, Azure Load Balancer may be appropriate, but it does not replace a web application firewall.

## 6. Decisions and confirmations required

Before finalising Section 2.3, SG3 should confirm:

- [ ] Whether the initial RouteWell deployment is single-region or multi-region.
- [ ] Whether the team agrees to evaluate Application Gateway WAF_v2 as the preferred option.
- [ ] Whether HTTPS (TCP 443) is the only public inbound application port.
- [ ] Which Web Tier backend addresses and health probe endpoint will be used.
- [ ] Whether TLS will terminate at the gateway, continue to the Web Tier, or both.
- [ ] How administrative access will be provided without exposing management ports to the internet.
- [ ] Whether cost and SKU requirements support the selected option.

SG2 should confirm the subnet layout and private address ranges, while the application/database owners should confirm the required internal ports.

## 7. Conclusion

Application Gateway WAF_v2 appears to provide the best initial balance for a regional RouteWell deployment because it combines HTTP/HTTPS routing, WAF protection, and connectivity to private backend addresses. Azure Load Balancer is designed for Layer 4 network traffic distribution, while Azure Front Door is better suited to global web delivery and multi-region scenarios.

SG3 must review this comparison and record its agreed decision before the proposed mechanism is treated as the approved RouteWell architecture.

## 8. Microsoft references

- [Azure Application Gateway overview](https://learn.microsoft.com/azure/application-gateway/overview)
- [Azure Application Gateway WAF overview](https://learn.microsoft.com/azure/web-application-firewall/ag/ag-overview)
- [Azure Load Balancer overview](https://learn.microsoft.com/azure/load-balancer/load-balancer-overview)
- [Azure Front Door overview](https://learn.microsoft.com/azure/frontdoor/front-door-overview)
- [Choose a load balancing solution in Azure](https://learn.microsoft.com/azure/architecture/guide/technology-choices/load-balancing-overview)
- [Internet ingress in Azure](https://learn.microsoft.com/azure/architecture/networking/guide/ingress)
