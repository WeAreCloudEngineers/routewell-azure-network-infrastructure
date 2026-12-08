
# Database Tier Host Requirements

## 1. Overview

This document identifies the current and projected host requirements for the Database tier of the RouteWell Multi-Tier VNet Architecture project.

The purpose is to determine the number of IP addresses required by the Database tier and provide a suitable subnet capacity for the network design.

According to the project brief, the Database tier requires 6 hosts today and 6 hosts within the next 6 months.

## 2. Current Database Host Requirements

The project brief specifies that the Database tier currently requires 6 hosts.

| Tier | Hosts Required Today |
|---|---:|
| Database | 6 |

These hosts represent the planned network capacity required for the Database tier.

## 3. Projected Database Host Requirements

The project brief specifies that the App tier is expected to double within 6 months. However, it does not specify an increase in the Database tier host count.

Therefore, the Database tier projection remains at 6 hosts for the 6-month period.

| Tier | Current Hosts | Projected Hosts (6 Months) |
|---|---:|---:|
| Database | 6 | 6 |

This projection is based strictly on the requirements provided in the project brief. Any additional Database hosts required for future expansion, replication, or high availability should be reviewed and approved by the project team.

## 4. Host Growth Analysis

| Description | Host Count |
|---|---:|
| Current Database hosts | 6 |
| Projected Database hosts | 6 |
| Additional hosts projected | 0 |
| Percentage growth | 0% |

There is no specified increase in Database host requirements within the 6-month projection period.

## 5. Subnet Capacity Considerations

The Database subnet must provide enough IP addresses for the 6 required hosts.

Azure reserves 5 IPv4 addresses in every subnet. Therefore, the subnet must provide at least 11 total addresses to support 6 hosts.

A /28 subnet provides:

- Total IP addresses: 16
- Azure-reserved IP addresses: 5
- Usable IP addresses: 11
- Required Database hosts: 6
- Remaining usable addresses: 5

A /28 subnet is therefore sufficient for the stated Database host requirement.

A larger subnet, such as /27, could provide more room for future expansion, but would use more of the available VNet address space.

## 6. Recommendation

Based on the current and projected requirements, a /28 subnet is the smallest suitable subnet size for the Database tier.

This recommendation supports the stated requirement of 6 Database hosts while leaving 5 usable IP addresses for additional resources.

The final Database subnet CIDR range must be allocated from the project's 10.10.0.0/16 VNet and checked against the Web and App subnet allocations to prevent overlapping IP ranges.

## 7. Assumptions and Limitations

1. The current Database host requirement is 6, as stated in the project brief.
2. The projected Database host requirement remains 6 because no Database growth is specified.
3. No additional Database replicas, standby hosts, or high-availability resources have been included because the brief does not specify them.
4. The /28 subnet recommendation is based on the stated host count and Azure's reserved IP addresses.
5. The final CIDR range is subject to coordination with the other subnet planning tasks.

## 8. Conclusion

The Database tier requires 6 hosts currently and is projected to require 6 hosts within the next 6 months.

A /28 subnet provides sufficient usable IP capacity for the stated requirement. The final subnet range should be confirmed as part of the overall VNet CIDR plan to ensure that all three tiers have non-overlapping address spaces.