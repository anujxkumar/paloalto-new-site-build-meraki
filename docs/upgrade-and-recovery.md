# PAN-OS upgrade and recovery on a new or long-stored unit

## 1. First boot
1. Console in (9600 8N1). Newer PAN-OS releases **don't accept admin/admin**. Use the device-specific initial password per Palo Alto's first-boot procedure (label or serial-based, depending on release), then set a new password.
2. If prompted, **exit ZTP** (answer yes) when no ZTP service/Panorama will be used. From config mode: `set system ztp disable`, then commit.
3. Set the management IP (see [`../configs/pa-new-site.set`](../configs/pa-new-site.set)) and verify `ping host 8.8.8.8` from the management plane.

## 2. Health check BEFORE any upgrade (essential on units stored for months or years)
~~~
show system info
show system resources
show jobs all
tail follow yes mp-log ms.log     # leave 15–20 minutes, watch for repeating errors
~~~
Repeating errors such as `pan_secure_conn_config_update_cb failed`, `recv error` or event-manager crashes **at idle** point to a damaged management-plane state. Don't upgrade on top of it: restart once; if it persists, factory reset (below); if it persists after reset, open a TAC case (possible storage fault).

## 3. Upgrade path
1. **Device → Licenses:** retrieve licences (needed for content updates).
2. **Device → Dynamic Updates:** install the latest **Applications and Threats** content the target release requires.
3. **Device → Software → Check Now:** follow the supported path. Major releases often need the **base image** of the intermediate feature release first, then the maintenance release.
4. For each hop: **Download → Install → Reboot**. After each reboot: `show system info | match sw-version` and the idle log check again.
5. Take a config export before the first hop (`Device → Setup → Operations → Export named configuration snapshot`).

## 4. Factory reset / maintenance mode
- CLI: `request system private-data-reset` (wipes config and logs, keeps the PAN-OS version).
- Maintenance mode: reboot, and at the boot prompt type **maint** (or use `debug system maintenance-mode`). Options include factory reset, reverting to a previous image, and FSCK.
- After a reset: first-boot password, ZTP exit and management IP again; then restore the config with `load config from <snapshot>` and commit (check the admin password after loading).

## 5. Rollback
- `request system software install version <previous>`, or select the other partition in maintenance mode.
- Configuration: `load config from <snapshot>.xml` → commit.
