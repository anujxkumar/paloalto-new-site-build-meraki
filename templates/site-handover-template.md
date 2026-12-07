# <SITE NAME> – Network Handover Document

| Field | Value |
|---|---|
| Site | |
| Address / access contact | (role only in shared copies) |
| Prepared by / date | |
| Version | |

## 1. Equipment inventory
| Device | Model | Serial | Firmware | Mgmt IP | Location / rack |
|---|---|---|---|---|---|
| Firewall | | `<serial>` | | | |
| Switch 1 | | | | | |
| AP 1 | | | | | |

## 2. Physical cabling map
| From device / port | To device / port | Cable | Purpose |
|---|---|---|---|

## 3. Firewall
### 3.1 Interfaces & zones
| Interface | Zone | IP / mask | Mode | Notes |
|---|---|---|---|---|
### 3.2 DHCP scopes & reservations
### 3.3 Security policies (summary)
| # | Name | From → To | Source | Destination | Service | Action | NAT |
|---|---|---|---|---|---|---|---|
### 3.4 Site-to-site VPN
| Tunnel | Peer | Local subnets | Remote subnets | P1 / P2 | Routing | Status |
|---|---|---|---|---|---|---|
### 3.5 Remote-access VPN
Portal, auth method, pool, split routes, timeouts, DNS, MFA.

## 4. Switching
VLAN table, port profile per port, uplinks/LACP, management VLAN.

## 5. Wireless
SSIDs → VLAN, security mode, AP management, controller/dashboard.

## 6. IP plan
| VLAN | Name | Subnet | Gateway | DHCP range |
|---|---|---|---|---|

## 7. Management access
How to reach each device (in-band, OOB, cloud), where credentials are stored (vault reference only).

## 8. Known gaps / open items
| # | Item | Risk | Owner | Due |
|---|---|---|---|---|

## 9. Verification checklist
- [ ] Internet from every VLAN
- [ ] Each tunnel up; test matrix attached
- [ ] Remote-access VPN tested
- [ ] Config backups (post-change) stored
- [ ] Monitoring / alerts added
