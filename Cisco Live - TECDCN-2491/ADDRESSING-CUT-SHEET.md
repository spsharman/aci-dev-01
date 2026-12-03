# Cut sheet - addressing and core peering - TECDCN-2491 (Cisco Live demo)

Scheme: [../CISCO-LIVE-ADDRESSING.md](../CISCO-LIVE-ADDRESSING.md). Status: **DONE on 1 Nov 2026** (peering and workloads). Cores, APIC, BFD and NetBox are changed; NetBox `release` of the old objects waits for the soak.

| Layer | State |
| --- | --- |
| Configuration | **done and applied**: `data/configuration-v1.nac.yaml` (the only version) has the peering `192.168.39.0/28` and the workloads `192.168.30-32.0/24` (section 6); `terraform plan` shows no changes |
| Tooling | used: `te_readdress.py --tenant TECDCN-2491`, `fx_aci_bfd.py unbind` / `step`, NetBox scripts |
| NetBox | **done**: `add` (26 objects), `cutover` (33 updates), workload prefixes `192.168.30-32.0/24` + gateways created, old `10.5.40-42.0/24` marked deprecated; `release` open (after the soak) |
| Core FX switches | **changed and saved** (`copy running-config startup-config`): 8 links on `192.168.39.x`, OSPF FULL, 8 BGP sessions Established (no reset, up 1d19h before and after), **BFD Up** on all 8 (multihop, 300 ms x 3) |
| APIC | **changed**: link addresses set by `te_readdress.py`, BFD re-enabled, then `terraform apply` of the workload change (30 added, 2 changed, 30 destroyed); no faults in the tenant |

Companion documents: [CUT-SHEET.md](CUT-SHEET.md) (the original build record, still valid except for the peering addresses) and [TEST-PLAN.md](TEST-PLAN.md).

## 1. Summary

| Item | Value |
| --- | --- |
| ACI tenant / VRF | `TECDCN-2491` / `vrf-01` |
| Decade | **30** (workloads `192.168.30-32.0/24`, peering at the end of the decade in `192.168.39.0/24`) |
| Peering VLAN / sub-interface | `17` / `Ethernet1/7.17` and `Ethernet1/8.17` on the four core FX switches |
| L3Out | `vrf-01-bgp-AS-64812` |
| BGP AS | ACI `64812`, core `64800` (VRF `core`) |
| Router IDs / leaf loopbacks | `110.1.11.1 / 110.2.11.1 / 210.1.11.1 / 210.2.11.1` / `110.1.11.11 / 110.2.11.11 / 210.1.11.11 / 210.2.11.11` (tenant number 11; **unchanged**) |
| Change | 8 x /31 peering links (16 addresses): old range starting `10.5.47.0` -> **`192.168.39.0/28`** |
| Frees | 10.5.47.0/28 (inside the tenant's own 10.5.40.0/21, **not** the 10.237.96.0/21; see section 1) |
| Not changed | loopbacks, router IDs, BGP neighbours (loopback to loopback), OSPF area, ASNs, the workload subnets |

**What this frees.** TECDCN-2491 never used the 10.237.96.0/21: its peering was already in its own `10.5.40.0/21`
(`10.5.47.0/28`). Moving it into decade 30 (peering and workloads `192.168.30-32.0/24`, both done) leaves the whole `10.5.40.0/21` free for other use once NetBox `release` runs. The reason to do it is consistency: all four Cisco Live tenants then follow the same rule.

## 2. Address plan

### 2.1 Decade 30

| Prefix | Use | State |
| --- | --- | --- |
| 10.5.40.0/24 - 10.5.42.0/24 | workload subnets **before** (own /21 `10.5.40.0/21`) | moved to 192.168.30-32 (section 6.2) |
| 192.168.30.0/24 - 192.168.32.0/24 | workload subnets **target** | gateways `.1` |
| 192.168.33.0/24 - 192.168.38.0/24 | spare | none |
| **192.168.39.0/24** | **peering container** (`192.168.39.0/28` used, rest spare) | L3Out sub-interfaces |

Rule for the peering /28: `192.168.39.0/28` = link 1 at offset 0 ... link 8 at offset 14. In each /31 the leaf (ACI) end is the even
address, the core end the odd one. The rest of `192.168.39.0/24` is unused and stays reserved to this tenant (a second peering block, a
firewall pair, etc.). Other Cisco Live decades: 10 = BRKDCN-2984, 20 = BRKDCN-2959, 30 = TECDCN-2491. Keep-out: 0 (dCloud vPod), 80, 150.

### 2.2 Peering links (`192.168.39.0/28`)

Cabling is the same for every tenant (checked against the live cores): leaf port 7 and 8 go to core `Ethernet1/7` and `Ethernet1/8` as shown. New last octet = old last octet - 0.

| # | /31 (new) | ACI leaf port | Leaf IP new (old) | Core switch and port | Core IP new (old) |
| --- | --- | --- | --- | --- | --- |
| 1 | 192.168.39.0/31 | 1101 eth1/7 | `192.168.39.0` (10.5.47.0) | L12-C93180YC-FX-01 Eth1/7.17 | `192.168.39.1` (10.5.47.1) |
| 2 | 192.168.39.2/31 | 1101 eth1/8 | `192.168.39.2` (10.5.47.2) | L12-C93180YC-FX-02 Eth1/8.17 | `192.168.39.3` (10.5.47.3) |
| 3 | 192.168.39.4/31 | 1102 eth1/7 | `192.168.39.4` (10.5.47.4) | L12-C93180YC-FX-02 Eth1/7.17 | `192.168.39.5` (10.5.47.5) |
| 4 | 192.168.39.6/31 | 1102 eth1/8 | `192.168.39.6` (10.5.47.6) | L12-C93180YC-FX-01 Eth1/8.17 | `192.168.39.7` (10.5.47.7) |
| 5 | 192.168.39.8/31 | 2101 eth1/7 | `192.168.39.8` (10.5.47.8) | L13-C93180YC-FX-01 Eth1/7.17 | `192.168.39.9` (10.5.47.9) |
| 6 | 192.168.39.10/31 | 2101 eth1/8 | `192.168.39.10` (10.5.47.10) | L13-C93180YC-FX-02 Eth1/8.17 | `192.168.39.11` (10.5.47.11) |
| 7 | 192.168.39.12/31 | 2102 eth1/7 | `192.168.39.12` (10.5.47.12) | L13-C93180YC-FX-02 Eth1/7.17 | `192.168.39.13` (10.5.47.13) |
| 8 | 192.168.39.14/31 | 2102 eth1/8 | `192.168.39.14` (10.5.47.14) | L13-C93180YC-FX-01 Eth1/8.17 | `192.168.39.15` (10.5.47.15) |

### 2.3 Per core switch

| Core switch | Sub-interface | Description | Old address | New address |
| --- | --- | --- | --- | --- |
| L12-C93180YC-FX-01 | Ethernet1/7.17 | aci-dev-01 1101/1/7.17 | 10.5.47.1/31 | `192.168.39.1/31` |
| L12-C93180YC-FX-01 | Ethernet1/8.17 | aci-dev-01 1102/1/8.17 | 10.5.47.7/31 | `192.168.39.7/31` |
| L12-C93180YC-FX-02 | Ethernet1/7.17 | aci-dev-01 1102/1/7.17 | 10.5.47.5/31 | `192.168.39.5/31` |
| L12-C93180YC-FX-02 | Ethernet1/8.17 | aci-dev-01 1101/1/8.17 | 10.5.47.3/31 | `192.168.39.3/31` |
| L13-C93180YC-FX-01 | Ethernet1/7.17 | aci-dev-01 2101/1/7.17 | 10.5.47.9/31 | `192.168.39.9/31` |
| L13-C93180YC-FX-01 | Ethernet1/8.17 | aci-dev-01 2102/1/8.17 | 10.5.47.15/31 | `192.168.39.15/31` |
| L13-C93180YC-FX-02 | Ethernet1/7.17 | aci-dev-01 2102/1/7.17 | 10.5.47.13/31 | `192.168.39.13/31` |
| L13-C93180YC-FX-02 | Ethernet1/8.17 | aci-dev-01 2101/1/8.17 | 10.5.47.11/31 | `192.168.39.11/31` |

All masks stay /31. The core NAT-redirect (`redirect-to-nat-gateway`) and exemption ACLs match `192.168.0.0/16` as a whole (checked on the cores), so the new addresses need **no ACL change**; BGP and BFD run between loopbacks, which are exempt.

### 2.4 Router IDs and BGP sessions (unchanged)

| Core switch | Core loopback0 | Peers (ACI leaf loopbacks, AS 64812) |
| --- | --- | --- |
| L12-C93180YC-FX-01 | 12.0.0.3 | 110.1.11.11 (1101), 110.2.11.11 (1102) |
| L12-C93180YC-FX-02 | 12.0.0.4 | 110.1.11.11 (1101), 110.2.11.11 (1102) |
| L13-C93180YC-FX-01 | 13.0.0.3 | 210.1.11.11 (2101), 210.2.11.11 (2102) |
| L13-C93180YC-FX-02 | 13.0.0.4 | 210.1.11.11 (2101), 210.2.11.11 (2102) |

## 3. Changes and order of execution

| Step | System | Change | State |
| --- | --- | --- | --- |
| 0 | all | Pre-checks (section 4) | done |
| 1 | NetBox | `add`: new objects `reserved` | done |
| 2 | Core FX + APIC | **remove BFD** on the 8 sessions, both ends together, one FX at a time (`fx_aci_bfd.py unbind`) | done |
| 3 | Core FX + APIC | the 8 links, core and APIC address in the same second, pod 1 then pod 2 (`te_readdress.py`) | done |
| 4 | Core FX + APIC | **re-enable BFD** on the 8 sessions (`fx_aci_bfd.py step`) | done |
| 5 | Terraform | `terraform plan` showed no `addr` or `peerCtrl` difference after steps 3 and 4 (no `refresh-only` needed); the workload change (section 6.2) was applied in the same run | done |
| 6 | NetBox | `cutover` | done |
| 7 | Docs and files | regenerate `core-routers/*.ios`, DNS, notes (section 7) | done |
| 8 | NetBox | after a soak: `release` of `10.5.47.0/28` (and the rest of `10.5.40.0/21`) | **open** (suggest 1 week) |

BFD is removed first because BFD on the old addresses would see the link gap and reset BGP, and the re-address tool treats any BGP reset as a
failure and puts the link back. BGP is loopback to loopback with a 180 s hold, so with BFD off the sessions ride through the few seconds a link is
re-addressed.

## 4. Pre-checks

| # | Check | How | Expected |
| --- | --- | --- | --- |
| P1 | The new /28 is free | NetBox `add` dry run; on each core `show ip route vrf core 192.168.39.0/24 longer-prefixes` | NetBox: no objects of another tenant; cores: no route |
| P2 | Nothing else uses `192.168.39.0/24` | `rg "192\.168\.39\."` over the repos (done 1 Nov: only the data files of this tenant after the change) | no other tenant |
| P3 | Old addresses and cabling as in section 2.2 | `te_readdress.py --tenant TECDCN-2491 status` (read-only) and `show lldp neighbors` on the cores | 8 x old addresses, OSPF FULL |
| P4 | Sub-interface `.17` exists on all four cores | `show running-config interface | include "\.17"` | present, with the old addresses |
| P5 | BGP / OSPF baseline | `show bgp vrf core ipv4 unicast summary`, `show ip ospf neighbors vrf core` on the four cores | all saved; every session Established |
| P6 | Config backup and checkpoint | save `show running-config` of the four FX under `core/bfd-rollout/backups/pre-tecdcn-2491-readdress/`; `checkpoint tecdcn-2491-readdress-<date>` on each | saved |
| P7 | Terraform deployed version matches | `cd "Cisco Live - TECDCN-2491" && terraform plan` (read-only) | only the `addr` / `peerCtrl` differences in section 6.3 on top of existing drift |
| P8 | `ha_test.py` running in a second terminal (continuous pings and BGP alerts) | `core/bfd-rollout/ha_test.py` | running through section 5 |

## 5. Execution

Tools live in `cisco/uktme-lab/core/bfd-rollout/` (all dry-run by default; `--apply` goes before the subcommand). APIC login is read in memory from this tenant's `terraform.tfvars` (`--tfvars`), nothing is written; the self-signed APIC certificate is pinned with `--cafile`.

### 5.1 Remove BFD (both ends, one FX at a time)

```bash
python3 fx_aci_bfd.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> unbind L12-FX-01        # dry run first (no --apply)
python3 fx_aci_bfd.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> --apply unbind L12-FX-01
#   then L12-FX-02, L13-FX-01, L13-FX-02 (or `unbind-all`, which stops at the first failure)
```

Each step removes `bfd` from the two leaf-loopback neighbours on that FX and clears the BFD flag on the matching APIC peer in the same moment,
then checks BGP is still Established on the FX and on the APIC and that no session reset. Tenant-scoped: no other tenant's BFD is touched (do
**not** use `rollback.py bgp-all` here, it removes BFD from every tenant, tech-elevate included).

### 5.2 Re-address the links

```bash
python3 te_readdress.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> run                    # dry run: lists the 8 changes
python3 te_readdress.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> --apply run pod1
python3 te_readdress.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> --apply run pod2
```

Per link the script (1) refuses to start unless the core and APIC hold the expected old address and OSPF is FULL, (2) sets the core sub-interface
address and the APIC `l3extRsPathL3OutAtt.addr` of `vrf-01-bgp-AS-64812` at the same moment, (3) waits for OSPF FULL on the new /31, (4) pings the leaf,
(5) checks that no BGP session anywhere has reset. On any failure that link is put back and the run stops. Then `copy running-config startup-config`
on the four FX. Rollback: `te_readdress.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> --apply rollback`; break-glass: the NX-OS checkpoint from P6.
Each link is down from the moment one end changes until both ends match (about 5 s to OSPF FULL measured on tech-elevate); OSPF dead is 40 s and the
loopback BGP hold is 180 s, so the sessions stay up. Pod 1 (links 1-4, L12 cores) first, verify, then pod 2 (links 5-8, L13 cores).

### 5.3 Re-enable BFD on the 8 sessions

```bash
python3 fx_aci_bfd.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> step L12-FX-01          # dry run first (no --apply)
python3 fx_aci_bfd.py --tenant TECDCN-2491 --tfvars "<path>/Cisco Live - TECDCN-2491/terraform.tfvars" --cafile <apic.pem> --apply step L12-FX-01
#   then L12-FX-02, L13-FX-01, L13-FX-02 (or `all`, which stops at the first failure)
```

`feature bfd` and the 300 ms x 3 timers are already on all four FX. Each step binds BFD on that FX for the two leaf loopbacks and sets the `bfd` flag on the
matching APIC peer in the same moment, checks BFD Up, BGP Established on the FX and the APIC, no up-time reset, no next-hop loss, no ping loss, and soaks.
On any failure it removes BFD on both ends and stops. Then `copy running-config startup-config`. IP first, BFD afterwards, so a failure can be attributed to one change.
Rollback: `aci_bfd_rollback.py --tenant TECDCN-2491 --apply` (APIC) and `fx_aci_bfd.py ... --apply unbind <FX>` (FX), then set `bfd: false` on the 4 peers in **every** version of `data/`.

### 5.4 Results (1 Nov 2026)

| Check | Result |
| --- | --- |
| P1-P8 | passed. Backups in `core/bfd-rollout/backups/pre-tecdcn-2491-readdress/` (git-ignored: they hold password hashes); NX-OS checkpoint `tecdcn-2491-readdress-20261101` on each FX |
| P7 finding | the live L3Out had an export-aggregate subnet `0.0.0.0/0` (`route-control-only`) that the data file lacked, so an apply would have deleted it. Restored in the file (section 6.1); the L3Out description also names the new block |
| BFD removal | 4 FX, both ends together, BGP Established throughout |
| Re-address | 8/8 links: applied in 2.1-2.4 s, OSPF FULL after 5-6 s, ping 0 % loss, no BGP reset anywhere. The HA monitor logged next-hop counts 2 -> 1 for the workload prefixes on each core during that core's link change (recovered at once) and one lost ping |
| BFD back | 8/8 Up (300 ms x 3); BGP up-time unbroken (1d19h before) |
| Workloads | `terraform apply`: 30 added, 2 changed (tenant and L3Out descriptions), 30 destroyed (the three `10.5.40-42` BDs and EPGs). No endpoints (4 L3Out neighbour MACs only) and no faults before or after. All four cores carry `192.168.30-32.0/24`; no `10.5.40-42` route is left |
| `terraform plan` afterwards | No changes |

### 5.5 Terraform

After the cores, APIC and BFD all verify: `terraform plan` in this folder must show no `addr` or `peerCtrl` difference. If clean, `terraform apply -refresh-only` to bring the state in line (do not edit the state by hand).
**Do not `terraform apply` the data before the links are re-addressed**: until then the cores still carry the old addresses and the apply would be the first half of the change with no matching core change.

## 6. Configuration files

### 6.1 `data/configuration-v1.nac.yaml` (done, applied)

This tenant has one version. Changed: the 8 `ip: 10.5.47.n/31` lines of the interface profiles -> `192.168.39.n/31`, and the two comments that name the block
(file header and L3Out description) -> `192.168.39.0/28`. `bfd: true` is already on the peers. Parses as YAML; no `10.5.47.` remains in the data file.

Also in this file: the extEPG `all-external-subnets` got its `0.0.0.0/0` export-route-control subnet back (see 5.4), and the L3Out description now names `192.168.39.0/28`.

Regenerated from the live cores after the change: the four `core-routers/*.ios` (new addresses, `bfd` on both neighbours). `CUT-SHEET.md` (build record) and `TEST-PLAN.md` carry the new addresses.

### 6.2 Workloads (done the same day)

The workload subnets moved from `10.5.40.0/24` - `10.5.42.0/24` to `192.168.30.0/24` - `192.168.32.0/24` (gateways `.1`): bridge domains, subnets, EPGs and VMM attachments are replaced (names follow the prefix), still `public`, linked to the L3Out, with the DHCP relay label. There were no endpoints, so nothing re-learned.
The `10.5.40.0/21` is released after the soak (open, also decide with `tn-demo-01`, which the 14 Oct plan gave the same block).

## 7. NetBox and documentation

Done on 1 Nov 2026: `add` (26 created), `cutover` (33 updates), `netbox_cl_workloads.py --tenant TECDCN-2491` (prefixes `192.168.30-32.0/24` and `.1` gateways), and the old `10.5.40-42.0/24` prefixes set to `deprecated` with a comment. Each stage was a dry run first, token only in the environment (unset afterwards), pinned certificate; re-runs show no changes. `release` is open. The commands below are kept for the record and for `release` / `revert`.

```bash
export NETBOX_URL=https://netbox.uktme.cisco.com      # NETBOX_TOKEN in the environment, never in a file
cd cisco/uktme-lab/netbox/scripts
python3 netbox_tech_elevate_readdress.py --tenant TECDCN-2491 add --cafile <lab-ca>.pem           # dry run
python3 netbox_tech_elevate_readdress.py --tenant TECDCN-2491 add --cafile <lab-ca>.pem --apply
#   later: cutover (after the network change), release (after the soak); revert undoes cutover
```

| Stage | New objects | Old objects (`10.5.47.0/28`, 16 addresses) |
| --- | --- | --- |
| `add` | refuses if anything else is in `192.168.39.0/24`; creates it as a container, `192.168.39.0/28`, the 8 /31 prefixes (VRF `core-to-TECDCN-2491:vrf-01`) and 16 addresses, all `reserved` (ACI end in `TECDCN-2491:vrf-01`, core end in `core`) | untouched |
| `cutover` | `active` | `deprecated` |
| `release` | unchanged | deleted; refuses unless every new object is `active` |
| `revert` | back to `reserved` | back to `active` |

After the change:

| # | Action |
| --- | --- |
| 1 | done: the four `core-routers/*.ios` regenerated from the live cores; `CUT-SHEET.md` and `TEST-PLAN.md` carry the new addresses |
| 2 | done: `netbox/scripts/netbox_tecdcn_2491.py` is marked superseded and refuses to run without `--legacy` (it would recreate the old `10.5.40-47` objects) |
| 3 | done: decade 30 and `192.168.39.0/28` in `subnets-and-router-id-notes.md` and `CISCO-LIVE-ADDRESSING.md` |
| 4 | open, after a soak (suggest 1 week): NetBox `release` of `10.5.47.0/28`; then the old `10.5.40.0/21` objects (workload `/24`s are `deprecated`, DHCP ranges `.128-.254` on `10.5.40-46` still exist) |
| 5 | open: DHCP scopes for `192.168.30-32.0/24` on the new dnsmasq DHCP server (not in `dhcpd.conf`) |

## 8. Core switch change (per FX)

The change is only the `ip address` line of the two sub-interfaces on each FX (BGP neighbours, OSPF, PIM and the NAT policy are untouched). Example, L12-C93180YC-FX-01:

```
interface Ethernet1/7.17
  ip address 192.168.39.1/31   ! was 10.5.47.1/31

interface Ethernet1/8.17
  ip address 192.168.39.7/31   ! was 10.5.47.7/31
```

Per-switch addresses are in section 2.3. `te_readdress.py` applies them one link at a time.

## 9. Rollback

| Layer | Rollback |
| --- | --- |
| Links | `te_readdress.py --tenant TECDCN-2491 ... --apply rollback` (per link, same checks). Break-glass: `rollback to checkpoint` from P6 on each FX |
| BFD | `fx_aci_bfd.py --tenant TECDCN-2491 ... --apply unbind <FX>` and `aci_bfd_rollback.py --tenant TECDCN-2491 --apply`, then `bfd: false` on the 4 peers in every version of `data/` (BFD on one end only takes BGP down) |
| Data files | reverse the mapping (new last octet n -> `10.5.47.0` + n) or `git checkout` the data files, then `terraform plan` |
| NetBox | `revert` (undoes `cutover`); `release` is not undone, so run it only after the soak |

## 10. Risks and open points

| # | Risk | Mitigation |
| --- | --- | --- |
| 1 | A link is down for a few seconds per change | pod by pod, auto-revert, BGP loopback to loopback with a 180 s hold |
| 2 | BFD on one end only drops BGP | `fx_aci_bfd.py` sets both ends in one step; every version has `bfd: true` |
| 3 | A `terraform apply` before the network change applies half the change | avoided: the apply ran only after links and BFD were done |
| 4 | A version outside this folder (a branch) still has the old addresses | merge the converted files first; `rg` check in section 6 |
| 5 | Leaving BFD on during the re-address makes BGP reset and the tool auto-reverts | remove BFD first (section 5.1) |
| 6 | `fx_aci_bfd.py unbind` is new and has had a syntax check and a dry-run review only | run its dry run first; fallback is the per-neighbour `no bfd` on the FX plus `aci_bfd_rollback.py --tenant TECDCN-2491 --apply` |
| 7 | Old range reused too early | only run `release` after the soak |
| 8 | NetBox token pasted in an earlier chat | rotate it before running the NetBox script |
