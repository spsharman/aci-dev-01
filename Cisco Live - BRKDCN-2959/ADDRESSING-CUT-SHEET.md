# Cut sheet - addressing and core peering - BRKDCN-2959 (Cisco Live demo)

Scheme: [../CISCO-LIVE-ADDRESSING.md](../CISCO-LIVE-ADDRESSING.md). Status: **DONE on 1 Nov 2026** (peering moved to `192.168.29.0/28`, BFD enabled on both ends, workloads moved to `192.168.20-22`). Soak running; NetBox `release` of the old range is the only step left, plus the DHCP scopes (section 7).

| Layer | State |
| --- | --- |
| Configuration versions in `data/` | **done**: the 12 versions that carry the peering links use the new addresses, the live L3Out model and `bfd: true` (section 6). The other 8 versions have no peering |
| Tooling | **ready**: `te_readdress.py`, `fx_aci_bfd.py`, NetBox script, all with a `BRKDCN-2959` profile |
| NetBox | **done**: peering objects cut over (new `active`, old `deprecated`), workload prefixes `192.168.20-22.0/24` and `.1` gateways created. `release` of `10.237.97.40-55` after the soak |
| Core FX switches | **changed**: 8 links re-addressed one at a time, BFD on the 8 multihop sessions. Live 1 Nov: OSPF area 0 FULL on all links, 8 of 8 BGP sessions Established (BGP never reset), each core receives the 3 workload prefixes. Pre-change configs in `core/bfd-rollout/backups/pre-brkdcn-2959-readdress/`, checkpoint `brkdcn-2959-readdress-20261101` on each FX |
| APIC | **applied** (version 16). `terraform plan` now reports no changes; BGP 8 of 8 Established, no faults. The other 19 versions were each validated with a plan (section 6.3) |

Companion documents: none.

## 1. Summary

| Item | Value |
| --- | --- |
| ACI tenant / VRF | `BRKDCN-2959` / `vrf-01` |
| Decade | **20** (workloads `192.168.20-22.0/24`, peering at the end of the decade in `192.168.29.0/24`) |
| Peering VLAN / sub-interface | `12` / `Ethernet1/7.12` and `Ethernet1/8.12` on the four core FX switches |
| L3Out | `vrf-01-bgp-to-core` |
| BGP AS | ACI `64803`, core `64800` (VRF `core`) |
| Router IDs / leaf loopbacks | `110.1.2.1 / 110.2.2.1 / 210.1.2.1 / 210.2.2.1` / `110.1.2.11 / 110.2.2.11 / 210.1.2.11 / 210.2.2.11` (tenant number 2; **unchanged**) |
| Change | 8 x /31 peering links (16 addresses): old range starting `10.237.97.40` -> **`192.168.29.0/28`** |
| Frees | 10.237.97.40/29 and 10.237.97.48/29 (10.237.97.40 - .55) |
| Not changed | loopbacks, router IDs, BGP neighbours (loopback to loopback), OSPF area, ASNs, the workload subnets |

## 2. Address plan

### 2.1 Decade 20

| Prefix | Use | State |
| --- | --- | --- |
| 192.168.10.0/24 - 192.168.12.0/24 | decade 10, **released** (belongs to BRKDCN-2984) | no longer used by this tenant |
| 192.168.20.0/24 - 192.168.22.0/24 | workload subnets, **live since 1 Nov 2026** (all versions in `data/`) | gateways `.1`, as in the presentation; the `6.6.6.x` bridge domain is VRF-local and not leaked, so it is unchanged |
| 192.168.23.0/24 - 192.168.28.0/24 | spare | none |
| **192.168.29.0/24** | **peering container** (`192.168.29.0/28` used, rest spare) | L3Out sub-interfaces |

Rule for the peering /28: `192.168.29.0/28` = link 1 at offset 0 ... link 8 at offset 14. In each /31 the leaf (ACI) end is the even
address, the core end the odd one. The rest of `192.168.29.0/24` is unused and stays reserved to this tenant (a second peering block, a
firewall pair, etc.). Other Cisco Live decades: 10 = BRKDCN-2984, 20 = BRKDCN-2959, 30 = TECDCN-2491. Keep-out: 0 (dCloud vPod), 80, 150.

### 2.2 Peering links (`192.168.29.0/28`)

Cabling is the same for every tenant (checked against the live cores): leaf port 7 and 8 go to core `Ethernet1/7` and `Ethernet1/8` as shown. New last octet = old last octet - 40.

| # | /31 (new) | ACI leaf port | Leaf IP new (old) | Core switch and port | Core IP new (old) |
| --- | --- | --- | --- | --- | --- |
| 1 | 192.168.29.0/31 | 1101 eth1/7 | `192.168.29.0` (10.237.97.40) | L12-C93180YC-FX-01 Eth1/7.12 | `192.168.29.1` (10.237.97.41) |
| 2 | 192.168.29.2/31 | 1101 eth1/8 | `192.168.29.2` (10.237.97.42) | L12-C93180YC-FX-02 Eth1/8.12 | `192.168.29.3` (10.237.97.43) |
| 3 | 192.168.29.4/31 | 1102 eth1/7 | `192.168.29.4` (10.237.97.44) | L12-C93180YC-FX-02 Eth1/7.12 | `192.168.29.5` (10.237.97.45) |
| 4 | 192.168.29.6/31 | 1102 eth1/8 | `192.168.29.6` (10.237.97.46) | L12-C93180YC-FX-01 Eth1/8.12 | `192.168.29.7` (10.237.97.47) |
| 5 | 192.168.29.8/31 | 2101 eth1/7 | `192.168.29.8` (10.237.97.48) | L13-C93180YC-FX-01 Eth1/7.12 | `192.168.29.9` (10.237.97.49) |
| 6 | 192.168.29.10/31 | 2101 eth1/8 | `192.168.29.10` (10.237.97.50) | L13-C93180YC-FX-02 Eth1/8.12 | `192.168.29.11` (10.237.97.51) |
| 7 | 192.168.29.12/31 | 2102 eth1/7 | `192.168.29.12` (10.237.97.52) | L13-C93180YC-FX-02 Eth1/7.12 | `192.168.29.13` (10.237.97.53) |
| 8 | 192.168.29.14/31 | 2102 eth1/8 | `192.168.29.14` (10.237.97.54) | L13-C93180YC-FX-01 Eth1/8.12 | `192.168.29.15` (10.237.97.55) |

### 2.3 Per core switch

| Core switch | Sub-interface | Description | Old address | New address |
| --- | --- | --- | --- | --- |
| L12-C93180YC-FX-01 | Ethernet1/7.12 | aci-dev-01 1101/1/7.12 | 10.237.97.41/31 | `192.168.29.1/31` |
| L12-C93180YC-FX-01 | Ethernet1/8.12 | aci-dev-01 1102/1/8.12 | 10.237.97.47/31 | `192.168.29.7/31` |
| L12-C93180YC-FX-02 | Ethernet1/7.12 | aci-dev-01 1102/1/7.12 | 10.237.97.45/31 | `192.168.29.5/31` |
| L12-C93180YC-FX-02 | Ethernet1/8.12 | aci-dev-01 1101/1/8.12 | 10.237.97.43/31 | `192.168.29.3/31` |
| L13-C93180YC-FX-01 | Ethernet1/7.12 | aci-dev-01 2101/1/7.12 | 10.237.97.49/31 | `192.168.29.9/31` |
| L13-C93180YC-FX-01 | Ethernet1/8.12 | aci-dev-01 2102/1/8.12 | 10.237.97.55/31 | `192.168.29.15/31` |
| L13-C93180YC-FX-02 | Ethernet1/7.12 | aci-dev-01 2102/1/7.12 | 10.237.97.53/31 | `192.168.29.13/31` |
| L13-C93180YC-FX-02 | Ethernet1/8.12 | aci-dev-01 2101/1/8.12 | 10.237.97.51/31 | `192.168.29.11/31` |

All masks stay /31. The core NAT-redirect (`redirect-to-nat-gateway`) and exemption ACLs match `192.168.0.0/16` as a whole (checked on the cores), so the new addresses need **no ACL change**; BGP and BFD run between loopbacks, which are exempt.

### 2.4 Router IDs and BGP sessions (unchanged)

| Core switch | Core loopback0 | Peers (ACI leaf loopbacks, AS 64803) |
| --- | --- | --- |
| L12-C93180YC-FX-01 | 12.0.0.3 | 110.1.2.11 (1101), 110.2.2.11 (1102) |
| L12-C93180YC-FX-02 | 12.0.0.4 | 110.1.2.11 (1101), 110.2.2.11 (1102) |
| L13-C93180YC-FX-01 | 13.0.0.3 | 210.1.2.11 (2101), 210.2.2.11 (2102) |
| L13-C93180YC-FX-02 | 13.0.0.4 | 210.1.2.11 (2101), 210.2.2.11 (2102) |

## 3. Changes and order of execution

| Step | System | Change | State |
| --- | --- | --- | --- |
| 0 | all | Pre-checks (section 4) | open |
| 1 | NetBox | `add`: new objects `reserved` | open |
| 2 | Core FX + APIC | the 8 links, core and `l3extRsPathL3OutAtt.addr` in the same second, pod 1 then pod 2 (`te_readdress.py`) | open |
| 3 | Core FX + APIC | BFD on the 8 sessions, one FX at a time, both ends together (`fx_aci_bfd.py`) | open |
| 4 | Terraform | `terraform plan` shows no `addr` / `peerCtrl` difference, then `apply -refresh-only` | open |
| 5 | NetBox | `cutover` | open |
| 6 | Docs and files | regenerate `core-routers/*.ios`, DNS, notes (section 7) | open |
| 7 | NetBox | after a soak: `release`, which frees `10.237.97.40/29` and `10.237.97.48/29` | open |

## 4. Pre-checks

| # | Check | How | Expected |
| --- | --- | --- | --- |
| P1 | The new /28 is free | NetBox `add` dry run; on each core `show ip route vrf core 192.168.29.0/24 longer-prefixes` | NetBox: no objects of another tenant; cores: no route |
| P2 | Nothing else uses `192.168.29.0/24` | `rg "192\.168\.29\."` over the repos (done 1 Nov: only the data files of this tenant after the change) | no other tenant |
| P3 | Old addresses and cabling as in section 2.2 | `te_readdress.py --tenant BRKDCN-2959 status` (read-only) and `show lldp neighbors` on the cores | 8 x old addresses, OSPF FULL |
| P4 | Sub-interface `.12` exists on all four cores | `show running-config interface | include "\.12"` | present, with the old addresses |
| P5 | BGP / OSPF baseline | `show bgp vrf core ipv4 unicast summary`, `show ip ospf neighbors vrf core` on the four cores | all saved; every session Established |
| P6 | Config backup and checkpoint | save `show running-config` of the four FX under `core/bfd-rollout/backups/pre-brkdcn-2959-readdress/`; `checkpoint brkdcn-2959-readdress-<date>` on each | saved |
| P7 | Terraform deployed version matches | `cd "Cisco Live - BRKDCN-2959" && terraform plan` (read-only) | only the `addr` / `peerCtrl` differences in section 6.3 on top of existing drift |
| P8 | `ha_test.py` running in a second terminal (continuous pings and BGP alerts) | `core/bfd-rollout/ha_test.py` | running through section 5 |

## 5. Execution

Tools live in `cisco/uktme-lab/core/bfd-rollout/` (all dry-run by default; `--apply` goes before the subcommand). APIC login is read in memory from this tenant's `terraform.tfvars` (`--tfvars`), nothing is written; the self-signed APIC certificate is pinned with `--cafile`.

### 5.1 Re-address the links

```bash
python3 te_readdress.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> run                    # dry run: lists the 8 changes
python3 te_readdress.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> --apply run pod1
python3 te_readdress.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> --apply run pod2
```

Per link the script (1) refuses to start unless the core and APIC hold the expected old address and OSPF is FULL, (2) sets the core sub-interface
address and the APIC `l3extRsPathL3OutAtt.addr` of `vrf-01-bgp-to-core` at the same moment, (3) waits for OSPF FULL on the new /31, (4) pings the leaf,
(5) checks that no BGP session anywhere has reset. On any failure that link is put back and the run stops. Then `copy running-config startup-config`
on the four FX. Rollback: `te_readdress.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> --apply rollback`; break-glass: the NX-OS checkpoint from P6.
Each link is down from the moment one end changes until both ends match (about 5 s to OSPF FULL measured on tech-elevate); OSPF dead is 40 s and the
loopback BGP hold is 180 s, so the sessions stay up. Pod 1 (links 1-4, L12 cores) first, verify, then pod 2 (links 5-8, L13 cores).

### 5.2 BFD on the 8 sessions

```bash
python3 fx_aci_bfd.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> step L12-FX-01          # dry run first (no --apply)
python3 fx_aci_bfd.py --tenant BRKDCN-2959 --tfvars "<path>/Cisco Live - BRKDCN-2959/terraform.tfvars" --cafile <apic.pem> --apply step L12-FX-01
#   then L12-FX-02, L13-FX-01, L13-FX-02 (or `all`, which stops at the first failure)
```

`feature bfd` and the 300 ms x 3 timers are already on all four FX. Each step binds BFD on that FX for the two leaf loopbacks and sets the `bfd` flag on the
matching APIC peer in the same moment, checks BFD Up, BGP Established on the FX and the APIC, no up-time reset, no next-hop loss, no ping loss, and soaks.
On any failure it removes BFD on both ends and stops. Then `copy running-config startup-config`. IP first, BFD afterwards, so a failure can be attributed to one change.
Rollback: `aci_bfd_rollback.py --tenant BRKDCN-2959 --apply` (APIC) and `fx_aci_bfd.py ... --apply unbind <FX>` (FX), then set `bfd: false` on the 4 peers in **every** version of `data/`.

### 5.3 Terraform

After the cores, APIC and BFD all verify: `terraform plan` in this folder must show no `addr` or `peerCtrl` difference. If clean, `terraform apply -refresh-only` to bring the state in line (do not edit the state by hand).
**Do not `terraform apply` the data before the links are re-addressed**: until then the cores still carry the old addresses and the apply would be the first half of the change with no matching core change.

## 6. Configuration files

### 6.1 Versions in `data/` (done)

All 20 versions were checked. **12 carry the peering links and use the new addresses; 8 need nothing.**

| Versions | Peering in the file | What changed |
| --- | --- | --- |
| 16 (`main.tf` loads it) | Yes, already the live model | the 8 `ip:` values -> `192.168.29.x/31` and `bfd: false` -> `true` on the 4 core peers |
| 01, 02, 03, 04, 12, 17, 18, 19, 20 | Yes, older model | converted to the version-16 model: new addresses, `router_id_as_loopback: false` with `110.x.2.1` / `210.x.2.1` router IDs and `110.x.2.11` / `210.x.2.11` loopbacks, BGP peers on the node profile (`12.0.0.3/.4`, `13.0.0.3/.4`) with `bfd: true`, `ospf: policy: OSPF_p2p` on each interface profile, the L3Out `ospf` block and the `OSPF_p2p` policy |
| 07, 08 (tenant `common`) | Yes, older model | same conversion |
| 05, 06, 09, 10, 11, 13, 14, 15 | No (shared L3Out) | none needed |

Why the older versions were converted and not just re-addressed: `main.tf` loads version 16 and the live APIC matches its model (node-level loopback peers, OSPF).
The older versions used BGP to the interface address with the router ID as loopback; applying one of them to the live fabric would replace the loopback BGP with
interface BGP and drop the sessions. Any version can now be applied safely once the network carries the new addresses.

Only `vrf-01-bgp-to-core` is touched. In versions 18-20 the second L3Out `vrf-02-nat-subnets` (`172.16.13.x` links to the NAT gateway) is unchanged, and the
commented-out static-route next hops in version 17 were updated so nobody uncomments a stale address.

### 6.2 How it was checked

- Every converted file parses as YAML and has no `10.237.97.40-55` and no interim `192.168.254.x` address left.
- Node, peer, interface and OSPF structure of all 12 is **identical to version 16** (compared programmatically: router IDs, loopbacks, peers with ASNs/TTL/`bfd`, every interface's node/port/VLAN/address and OSPF policy, the OSPF area and the policy), re-run 1 Nov after the final addresses.

### 6.3 `terraform plan` against the live APIC

Read-only `terraform plan` against the live APIC, 1 Nov 2026, version 16 (the one `main.tf` loads), with the final addresses: **9 to add, 22 to change, 9 to destroy.**
The existing drift on its own is 9 / 10 / 9 (mostly leaked-route resources and the DHCP relay), so the **12 extra changes are exactly this change**:

| Change | Detail |
| --- | --- |
| 8 x `l3extRsPathL3OutAtt.addr` updated **in place** | `10.237.97.40/31` -> `192.168.29.0/31`, `.42` -> `.2`, `.44` -> `.4`, `.46` -> `.6`, `.48` -> `.8`, `.50` -> `.10`, `.52` -> `.12`, `.54` -> `.14` |
| 4 x BGP peer `peerCtrl` | `null` -> `bfd` (`12.0.0.3`, `12.0.0.4`, `13.0.0.3`, `13.0.0.4`) |

No peer or interface is recreated. Earlier plans with the interim `192.168.254.x` addresses gave the same shape for versions 16, 01 and 18 (in place; 9/22/9, 5/30/103, 88/26/18),
and for versions 07 and 08 (tenant `common`) the L3Out is created in `common` (a design difference that was there before). Re-run `terraform plan` for the version you intend to use.

### 6.4 Rule for the future

`rg "10\.237\.97\.(4[0-9]|5[0-5])" data` must return nothing in every version and branch.

## 7. NetBox and documentation

NetBox is not reachable from the tooling session. The script was tested on an in-memory fake (all tenants, dry-run `add`, nothing written). Run each stage as a dry run first, with the token in the environment only.

```bash
export NETBOX_URL=https://netbox.uktme.cisco.com      # NETBOX_TOKEN in the environment, never in a file
cd cisco/uktme-lab/netbox/scripts
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2959 add --cafile <lab-ca>.pem           # dry run
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2959 add --cafile <lab-ca>.pem --apply
#   later: cutover (after the network change), release (after the soak); revert undoes cutover
```

| Stage | New objects | Old objects (`10.237.97.40`...) |
| --- | --- | --- |
| `add` | refuses if anything else is in `192.168.29.0/24`; creates `192.168.29.0/24` (container), `192.168.29.0/28`, the 8 /31 prefixes and 16 addresses, all `reserved` (ACI end in `BRKDCN-2959:vrf-01`, core end in `core`; interface assignment and tags copied from the old address) | untouched |
| `cutover` | `active` | `deprecated`, comment names the replacement |
| `release` | unchanged | deleted; refuses unless every new object is `active` |
| `revert` | back to `reserved` | back to `active` |

The profile assumes the VRFs `BRKDCN-2959:vrf-01`, `core` and `core-to-BRKDCN-2959:vrf-01` and exits if the tenant or `core` is missing (override with `--vrf-outside` / `--vrf-peer`).
Only objects of tenant BRKDCN-2959 (or with no tenant) are moved or deleted.

After the change (same day unless noted):

| # | Action |
| --- | --- |
| 1 | **Done.** The four `core-routers/L1x-C93180YC-FX-0x.ios` files carry the new addresses and `bfd`; each stanza was checked against the live running config |
| 2 | **Done in the repo, not deployed.** `dnsmasq/hosts*` and `interfaces.csv` use the new addresses (16 lines per hosts file, 8 in the CSV); deploy to ns1/ns2 as usual. **Open:** `a-records.txt` / `.csv` records `r33`-`r34` `-tor/-ts` sit on live peering addresses (`10.237.97.42/43/50/51`): confirm stale and remove (not touched) |
| 3 | **Done.** `core/route-filtering.ios` now permits `192.168.29.0/29` and `.8/29` in place of the old two /29s (list not applied on any core). The `netbox/import-data/*.csv` files hold no rows for this range |
| 4 | **Done** in `subnets-and-router-id-notes.md` |
| 5 | After a soak (suggest 1 week): NetBox `release` (**not done yet**) |
| 6 | **Open:** DHCP scopes for `192.168.20-22.0/24` on the DHCP server (the scopes are not in this repo) |

## 8. Core switch change (per FX)

The change is only the `ip address` line of the two sub-interfaces on each FX (BGP neighbours, OSPF, PIM and the NAT policy are untouched). Example, L12-C93180YC-FX-01:

```
interface Ethernet1/7.12
  ip address 192.168.29.1/31   ! was 10.237.97.41/31

interface Ethernet1/8.12
  ip address 192.168.29.7/31   ! was 10.237.97.47/31
```

Per-switch addresses are in section 2.3. `te_readdress.py` applies them one link at a time.

## 9. Rollback

| Layer | Rollback |
| --- | --- |
| Links | `te_readdress.py --tenant BRKDCN-2959 ... --apply rollback` (per link, same checks). Break-glass: `rollback to checkpoint` from P6 on each FX |
| BFD | `fx_aci_bfd.py --tenant BRKDCN-2959 ... --apply unbind <FX>` and `aci_bfd_rollback.py --tenant BRKDCN-2959 --apply`, then `bfd: false` on the 4 peers in every version of `data/` (BFD on one end only takes BGP down) |
| Data files | reverse the mapping (new last octet n -> `10.237.97.40` + n) or `git checkout` the data files, then `terraform plan` |
| NetBox | `revert` (undoes `cutover`); `release` is not undone, so run it only after the soak |

## 10. Risks and open points

| # | Risk | Mitigation |
| --- | --- | --- |
| 1 | A link is down for a few seconds per change | pod by pod, auto-revert, BGP loopback to loopback with a 180 s hold |
| 2 | BFD on one end only drops BGP | `fx_aci_bfd.py` sets both ends in one step; every version has `bfd: true` |
| 3 | A `terraform apply` before the network change applies half the change | do not apply until the links and BFD are done |
| 4 | A version outside this folder (a branch) still has the old addresses | merge the converted files first; `rg` check in section 6 |
| 5 | NetBox re-import recreates the old objects | remove the old rows from the CSVs (section 7) |
| 6 | Old range reused too early | only run `release` after the soak |
| 7 | NetBox token pasted in an earlier chat | rotate it before running the NetBox script |
