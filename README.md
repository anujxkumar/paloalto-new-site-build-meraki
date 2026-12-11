# Palo Alto new-site build: lab to production (PA-400 series + Meraki)

> **Use this when:** bringing a stored or new Palo Alto online for a new site, connecting it to an existing HQ over IPsec, and cabling a Meraki switch stack and APs behind it.
> **Platforms:** PAN-OS 10.2–11.x / 12.x, PA-440, Meraki MS210 stack, Meraki MR  ·  **Effort:** 1–2 days  ·  **Risk:** Medium

> [!NOTE]
> **In plain words:** A step-by-step build of a new office network: bring the Palo Alto firewall online, connect it securely to head office, then set up the Meraki switches and Wi-Fi behind it, without disturbing the sites that already work.
>
> **Who it helps:** Engineers opening a new site.  
> **What you end up with:** A new site online and connected to head office, with wired and wireless working.  
> **Real-world size:** 1–2 days.

**At a glance**

```mermaid
flowchart LR
  ISP["ISP circuit"] --> PA["Palo Alto<br/>firewall"]
  PA --> MS["Meraki switches<br/>VLANs"]
  MS --> MR["Meraki APs"]
  MS --> D["Wired devices"]
  PA <-- "S2S VPN" --> HQ["Other sites"]
```

## Contents
- [Repository contents](#repository-contents)
- [1. Overview & scope](#1-overview--scope)
- [2. Review / discovery](#2-review--discovery)
- [3. Planning](#3-planning)
- [4. Deployment / configuration](#4-deployment--configuration)
- [5. Validation & testing](#5-validation--testing)
- [6. Rollback](#6-rollback)
- [7. Findings & exceptions](#7-findings--exceptions)
- [8. Lessons learned](#8-lessons-learned)
- [References](#references)

## Repository contents
| Path | What it is |
|---|---|
| [`configs/pa-new-site.set`](configs/pa-new-site.set) | PAN-OS `set` commands: management, WAN, LACP aggregate, VLAN subinterfaces, zones, DHCP, NAT, baseline policies |
| [`docs/upgrade-and-recovery.md`](docs/upgrade-and-recovery.md) | Upgrade path, idle health check, factory reset, maintenance mode, ZTP exit, first-boot password |
| [`docs/meraki-stack-and-aps.md`](docs/meraki-stack-and-aps.md) | Meraki dashboard steps: stack, LACP to the firewall, port profiles, AP claim and SSID-to-VLAN |
| [`scripts/pan-health-check.txt`](scripts/pan-health-check.txt) | PAN-OS CLI bundle: system, management plane, interfaces, LACP, VPN, sessions |
| [`scripts/Export-MerakiSwitchPorts.ps1`](scripts/Export-MerakiSwitchPorts.ps1) | Export every switch port (VLANs, mode, enabled, LACP) via the Meraki Dashboard API for the cabling table |

---

## 1. Overview & scope
Management access → firmware → WAN → IPsec to HQ (without disturbing existing tunnels) → LAN/VLANs → switch stack cabling → APs → verification.

---

## 2. Review / discovery
| Collect | Why |
|---|---|
| HQ running-config | To build the matching tunnel and see existing tunnel numbers, /30s and PSKs |
| ISP handoff: WAN IP / mask / gateway | **Confirm on the day.** Circuits change between order and install |
| Device history: new, RMA, or **in storage for years**? | Long-dormant units fail upgrades differently (see F1) |
| Switch model and count, uplink plan | LACP/aggregate design |
| Existing AP count and SSID/VLAN tagging | New APs must match |

```bash
# On the HQ config: what tunnels and /30s already exist?
grep -n -i "ike\|ipsec\|tunnel\.\|gateway\|peer-address\|169.254" hq-running-config.xml
```

---

## 3. Planning

### VLAN plan (example)
| VLAN | Name | Subnet | Firewall | Switch |
|---|---|---|---|---|
| 10 | Guest | 10.50.10.0/24 | Subinterface ae1.10 | Tagged on trunk / AP ports |
| 11 | Trust | 10.50.11.0/24 | ae1.11 | Access on user ports |
| 12 | Voice | 10.50.12.0/24 | ae1.12 | Voice VLAN |
| 13 | Student/IoT | 10.50.13.0/24 | ae1.13 | Tagged on AP ports |

> On the Palo Alto, VLANs are just **subinterface tags** on the aggregate. No VLAN objects are needed. The switch is pure L2 and only needs port tagging.

### Cabling (example)
| Firewall | → | Switch | Purpose |
|---|---|---|---|
| ethernet1/5 + 1/6 (ae1) | → | SW1 port 47 + SW2 port 47 (LACP) | Trunk, VLANs 10–13 |
| ethernet1/4 | → | standalone | Separate interface, not in the aggregate |
| MGT | → | SW1 port 1 (mgmt VLAN) | Out-of-band management |

---

## 4. Deployment / configuration

### Phase 1 — Management & firmware
Before anything else, run the health bundle in [`scripts/pan-health-check.txt`](scripts/pan-health-check.txt) and watch the management-plane log at idle (see F1). Full upgrade and recovery procedure: [`docs/upgrade-and-recovery.md`](docs/upgrade-and-recovery.md).
```
configure
set deviceconfig system ip-address <MGT_IP> netmask 255.255.255.0 default-gateway <MGT_GW>
set deviceconfig system dns-setting servers primary 1.1.1.1
commit
```
- Factory-fresh units on newer PAN-OS do **not** accept `admin/admin`. The initial password is device-specific (see the label, or the vendor's first-boot procedure).
- If prompted, **exit ZTP**. With no ZTP or Panorama reachable, it blocks configuration commits. Use `set system ztp disable`.
- Upgrade along the **supported upgrade path** (base image, then the target). Download each version, install, reboot, verify.

### Phase 2 — WAN
```
set network interface ethernet ethernet1/1 layer3 ip <WAN_IP>/<MASK>
set network virtual-router default routing-table ip static-route default destination 0.0.0.0/0 nexthop ip-address <ISP_GW>
```
> Leaf vs list: `nexthop ip-address` is a **leaf**, so `set` overwrites it. An interface `ip` is a **list**, so you must `delete` the old value, then `set` the new one, or the interface ends up with both.

### Phase 3 — IPsec to HQ
Follow [paloalto-fortigate-aws-s2s-vpn](https://github.com/anujxkumar/paloalto-fortigate-aws-s2s-vpn). Use a **new** tunnel number, a **new** /30 and a **new** PSK. Do **not** touch the existing tunnels on HQ.

### Phase 4 — LAN, switch stack, APs
The complete firewall side (management, WAN, LACP aggregate, VLAN subinterfaces, zones, DHCP, NAT, baseline policies) is in [`configs/pa-new-site.set`](configs/pa-new-site.set). Replace the `<PLACEHOLDERS>`, then paste it in configure mode, check, and commit:
```
configure
# paste the edited set commands
validate full
commit description "new site baseline"
```
Meraki dashboard steps (stack, LACP, port profiles, AP claim, SSID→VLAN) are in [`docs/meraki-stack-and-aps.md`](docs/meraki-stack-and-aps.md).

1. Create ae1 with members 1/5 and 1/6, LACP active, then subinterfaces `.10–.13` with zones and DHCP.
2. Meraki: stack SW1 + SW2 (stacking cables), set a 2-port LACP aggregate toward the firewall, and set the trunk to native VLAN 1 (or the management VLAN) with allowed VLANs 10–13.
3. AP ports: trunk, native = AP management VLAN, allowed = the SSID VLANs.
4. New APs: claim them in the dashboard, add to the network, apply the **same** SSID→VLAN mapping as the existing APs, then patch and verify.
5. Export the as-built port table with [`Export-MerakiSwitchPorts.ps1`](scripts/Export-MerakiSwitchPorts.ps1) and compare it with the cabling table:
   ```powershell
   $env:MERAKI_API_KEY = '<key>'      # never commit it
   .\scripts\Export-MerakiSwitchPorts.ps1 -NetworkId L_123456789012345678 -OutCsv .\site-switchports.csv
   ```

---

## 5. Validation & testing
| Test | Command |
|---|---|
| Management plane stable at idle | `tail follow yes mp-log ms.log` (15–20 min, no repeating errors) |
| WAN up | `ping source <WAN_IP> host 8.8.8.8` |
| Tunnel up both ends | `show vpn ipsec-sa`, plus HQ side |
| Existing HQ tunnels unaffected | `show vpn flow` on HQ, before and after |
| LACP bundle | `show lacp aggregate-ethernet ae1` |
| Each VLAN gets DHCP and internet | Test laptop on each port type |
| New APs broadcast the correct SSIDs/VLANs | Client on each SSID gets the right subnet |

---

## 6. Rollback
- Firmware: `request system software install version <previous>`, or select the old partition at boot.
- Configuration: `load config from <snapshot>` + commit.
- HQ: delete only the new tunnel, gateway, route and policies, or revert to the pre-change snapshot.

---

## 7. Findings & exceptions
| # | Symptom | Root cause | Fix |
|---|---|---|---|
| F1 | Software install kicked the session back to `login:`, and the logs showed `pan_secure_conn_config_update_cb failed` and a failed load of an internal `ccp.txt` | Corrupted internal management-plane trust store on a unit **dormant for ~3 years** | Restart, then **factory reset**; check for a clean idle log before any further install |
| F2 | After the reset, commits were blocked | ZTP mode was active on the factory-fresh image | Exit ZTP / `set system ztp disable` |
| F3 | `admin/admin` rejected after the reset | Newer PAN-OS uses a device-unique initial password | Use the vendor first-boot procedure (label or serial-based password) |
| F4 | ISP circuit changed (new IP and mask) before install | Order changed after the design | Re-confirm the WAN handoff on install day; fixed with leaf `set` + list `delete/set` |
| F5 | The new tunnel reused the /30 and **the PSK** from an existing HQ tunnel | The tunnel object was cloned | New /30 and PSK; existing tunnel untouched |
| F6 | IPsec crypto profile mismatch between the new site and HQ | Different defaults on each device | Flagged as an open gap; align before go-live |
| F7 | Design assumed a 3-port LACP | The actual cabling was 2 ports (1/5 + 1/6); 1/4 is standalone | Corrected the design and port tables |

---

## 8. Lessons learned
1. **A long-stored firewall is not "new".** Check management-plane health at idle before installing anything.
2. Never change an existing production tunnel when adding a new site. Build alongside it.
3. Write the **physical cabling table** from what's actually patched, not from the design.
4. Keep a register of tunnel numbers, /30s and PSK references across the estate.

---

## Symptoms and error messages this guide helps with

If you searched for one of these, you're in the right place:

- **Palo Alto PA-400 firmware recovery / maintenance mode**: Recovery steps.
- **Palo Alto zero touch provisioning (ZTP) for a new site**: ZTP onboarding.
- **Meraki switch stack not coming online behind a Palo Alto firewall**: Uplink, VLAN and DHCP checks.
- **Palo Alto aggregate Ethernet and subinterfaces for VLANs**: Interface design.

## References
**Palo Alto Networks (PAN-OS)**
- [Perform the initial setup and configuration](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-admin/getting-started/integrate-the-firewall-into-your-management-network/perform-initial-configuration)
- [PAN-OS upgrade guide](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-upgrade)
- [Determine the upgrade path](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-upgrade/upgrade-pan-os/upgrade-the-firewall-pan-os/determine-the-upgrade-path)
- [Configure an aggregate interface group](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-networking-admin/configure-interfaces/configure-an-aggregate-interface-group)
- [Configure an interface as a DHCP server](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-networking-admin/dhcp/configure-an-interface-as-a-dhcp-server)
- [Revert firewall configuration changes](https://docs.paloaltonetworks.com/pan-os/11-1/pan-os-admin/firewall-administration/manage-configuration-backups/revert-firewall-configuration-changes)
- [Set up an IPSec tunnel](https://docs.paloaltonetworks.com/network-security/ipsec-vpn/administration/set-up-site-to-site-vpn/set-up-ipsec/set-up-an-ipsec-tunnel)

**Cisco Meraki**
- [Switch stacks](https://documentation.meraki.com/MS/Stacking/Switch_Stacks)
- [Switch ports](https://documentation.meraki.com/MS/Port_and_VLAN_Configuration/Switch_Ports)
- [Dashboard API: get device switch ports](https://developer.cisco.com/meraki/api-v1/get-device-switch-ports/)
- [Dashboard API: get network switch link aggregations](https://developer.cisco.com/meraki/api-v1/get-network-switch-link-aggregations/)
