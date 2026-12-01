 
# Database Tier Host Requirements

## 1. Overview
This document defines the current and projected host requirements
for the Database tier in the Routewell Azure network infrastructure.

## 2. Database Tier Architecture
- Deployment model: [VM or managed database]
- Database subnet: [Confirmed subnet name]
- Database subnet CIDR: [Confirmed CIDR]
- Database purpose: Store and manage application data.

## 3. Current Host Requirements

| Requirement | Value |
|---|---|
| Current database hosts | [Number] |
| Deployment type | [Confirmed type] |
| Primary database hosts | [Number] |
| Standby/replica hosts | [Number or N/A] |

## 4. Projected Host Requirements

| Requirement | Value |
|---|---|
| Projection period | [Agreed period] |
| Projected database hosts | [Number] |
| Additional hosts required | [Number] |
| Growth assumption | [Explanation] |

## 5. Host Capacity Calculation

Explain how the current and projected host counts were determined.

## 6. Subnet Capacity Considerations

- Proposed subnet CIDR: [Confirmed or recommended CIDR]
- Total IP addresses: [Number]
- Azure-reserved IP addresses: 5
- Usable IP addresses: [Number]
- Additional capacity: [Explanation]

## 7. Assumptions and Constraints

Document the assumptions used in the calculations and any
requirements that still need confirmation.

## 8. Conclusion

Summarize the database tier's current capacity requirements
and future scaling needs.

## 9. References

- Microsoft Azure IP address planning documentation.
- Relevant Routewell project architecture documents.