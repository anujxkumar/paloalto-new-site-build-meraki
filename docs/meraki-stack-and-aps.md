# Meraki switch stack and APs behind the Palo Alto

## 1. Claim and prepare
1. **Organization → Inventory → Claim:** add the switch and AP serials or the order number. Make sure licences cover them.
2. **Network-wide → Add devices** to the site network. Set names (`<SITE>-SW01`, `<SITE>-SW02`, `<SITE>-AP01`…) and addresses.

## 2. Stack
3. Cable the stacking ports (SW1 port A ↔ SW2 port B, SW2 A ↔ SW1 B for a ring).
4. **Switching → Switch stacks → Add a stack:** select both members (the dashboard detects connected stack ports). Wait until both show as stack members online.

## 3. LACP to the firewall
5. **Switching → Switch ports:** select **SW1 port 47** and **SW2 port 47** → **Aggregate** (cross-stack link aggregation).
6. Edit the aggregate: **Type Trunk**, Native VLAN = 1 (or your management VLAN), **Allowed VLANs** `1,10-13`.
7. On the Palo Alto, ae1 with 1/5 and 1/6 in LACP **active** ([`../configs/pa-new-site.set`](../configs/pa-new-site.set)). Verify with `show lacp aggregate-ethernet ae1` (both members **Selected**).

## 4. Port profiles
| Port role | Type | Native / Access VLAN | Allowed VLANs | Notes |
|---|---|---|---|---|
| User desk ports | Access | 11 | — | Voice VLAN 12 if IP phones |
| AP ports | Trunk | AP mgmt VLAN (e.g. 11) | 10,11,13 | PoE on; same on every AP port |
| Printers / IoT | Access | 13 | — | |
| Uplink to firewall | Trunk (aggregate) | 1 | 1,10-13 | See step 6 |

Use **Switching → Port profiles** (or tags) so every AP port is configured identically.

## 5. APs
8. Connect the APs to AP ports; they come online and download firmware.
9. **Wireless → SSIDs:** confirm the existing SSIDs' **VLAN tagging** (Access control → Client IP and VLAN → *Bridge mode* with VLAN 10 Guest / 11 Corp / 13 IoT). New APs inherit the network's SSID settings automatically.
10. **Wireless → Radio settings:** check channels/power after all APs are up; use the RF profile the existing APs use.

## 6. Verify
- **Switching → Switches:** both members online, no port errors on the aggregate.
- **Wireless → Access points:** all online; connect a client to each SSID and confirm it gets the right subnet (10.50.10.x guest, 10.50.11.x corp…).
- Export the port configuration with [`Export-MerakiSwitchPorts.ps1`](../scripts/Export-MerakiSwitchPorts.ps1) for the handover cabling table.
