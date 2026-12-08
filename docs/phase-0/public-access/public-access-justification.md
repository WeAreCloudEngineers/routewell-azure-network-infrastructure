# 2.3 Public Access Mechanism

**Project:** RouteWell — Multi-Tier Azure VNet Architecture  
**Phase:** Phase 0 — Design  
**Subgroup:** SG3 — Public Access Mechanism  
**Author:** Emmanuel Chinonso Ijeomah

## Selected Mechanism

Standard SKU Azure Public IP (static IPv4) associated directly with the Web VM's network interface (NIC).

## Design Justification

RouteWell will expose its public-facing dispatch application through a Standard SKU Azure Public IP address associated directly with the Web VM's network interface, establishing a single public entry point into the architecture. The Web subnet's Network Security Group (NSG) will explicitly permit inbound HTTP traffic on TCP port 80 while denying unnecessary inbound connections, enforcing the principle of least privilege. The Application and Database VMs will retain private IP addresses only, with NSG rules restricting Web-to-Application communication to TCP port 3000 and Application-to-Database communication to TCP port 5432 while denying direct Web-to-Database access, addressing RouteWell's compliance and network segmentation requirements. A public load balancer and Application Gateway are not required for the initial single-Web-VM deployment, thereby avoiding additional infrastructure costs and operational complexity while satisfying the client's current requirements. Although this design accepts a single point of failure for the initial deployment, future production improvements should include HTTPS with TLS encryption on TCP port 443 and multiple Web VMs behind a suitable load-balancing service to improve security, availability and scalability.