# Cut sheet - addressing and core peering - BRKDCN-2984 (Cisco Live demo)

Scheme: [../CISCO-LIVE-ADDRESSING.md](../CISCO-LIVE-ADDRESSING.md). Status: **DONE on 1 Nov 2026** (cores re-addressed to `192.168.19.0/28`, L3Out `vrf-01-bgp-to-core` built in all 7 versions and applied, BFD on both ends, 8 of 8 BGP sessions Established). NetBox is updated (`add` + `cutover`, section 7); one pre-existing problem in versions 10 and 11 is described in section 6.3.

| Layer | State |
| --- | --- |
| Configuration versions in `data/tenant/` | **done**: all 7 numbered versions (1, 2, 3, 4, 5, 10, 11) carry the L3Out with the new addresses and `bfd: true` (section 6). `blueprints/` and `excluded/` belong to another tenant (`demo`) and are not part of this change |
| Tooling | **ready**: `te_readdress.py --tenant BRKDCN-2984` (core + APIC), `fx_aci_bfd.py --tenant BRKDCN-2984` (BFD), NetBox script profile |
| NetBox | **done 1 Nov**: `add` (26 objects) and `cutover` (new `active`, old `deprecated`) applied; a re-run reports no changes. `release` of the old `10.237.97.56-71` objects after the soak |
| Core FX switches | **changed**: 8 sub-interfaces re-addressed, `bfd` on the 8 neighbours, and OSPF enabled on the four L13 `.13` sub-interfaces (it was missing, section 6.3). Saved to startup-config. Checkpoint `brkdcn-2984-readdress-20261101` on each FX |
| APIC | **applied** (version 11, the deployed one): the L3Out, the OSPF policy and the public leaks. 8 of 8 BGP sessions Established, 8 of 8 BFD sessions Up, no faults |

Companion documents: none.

## 1. Summary

| Item | Value |
| --- | --- |
| ACI tenant / VRF | `BRKDCN-2984` / `vrf-01` |
| Decade | **10** (workloads `192.168.10-12.0/24`, peering at the end of the decade in `192.168.19.0/24`) |
| Peering VLAN / sub-interface | `13` / `Ethernet1/7.13` and `Ethernet1/8.13` on the four core FX switches |
| L3Out | `vrf-01-bgp-to-core` in `vrf-01`, domain `BRKDCN-2984.vrf-01`, OSPF area 0 + loopback-to-loopback eBGP with BFD (**deployed 1 Nov 2026**) |
| BGP AS | ACI `64804`, core `64800` (VRF `core`) |
| Router IDs / leaf loopbacks | `110.1.4.1 / 110.2.4.1 / 210.1.4.1 / 210.2.4.1` / `110.1.4.11 / 110.2.4.11 / 210.1.4.11 / 210.2.4.11` (tenant number 4; **unchanged**) |
| Change | 8 x /31 peering links (16 addresses): old range starting `10.237.97.56` -> **`192.168.19.0/28`** |
| Frees | 10.237.97.56/29 and 10.237.97.64/29 (10.237.97.56 - .71) |
| Not changed | loopbacks, router IDs, the core BGP neighbours (loopback to loopback), OSPF area, ASNs, the workload subnets `192.168.10-12.0/24` |

## 2. Address plan

### 2.1 Decade 10

| Prefix | Use | State |
| --- | --- | --- |
| 192.168.10.0/24 - 192.168.12.0/24 | workload subnets | already in use by this tenant (7 files each); **no change** |
| 192.168.13.0/24 - 192.168.18.0/24 | spare | one `192.168.13.1/24` appears in the 2984 files, nothing else uses 13-18 for this tenant |
| **192.168.19.0/24** | **peering container** (`192.168.19.0/28` used, rest spare) | L3Out sub-interfaces |

Rule for the peering /28: `192.168.19.0/28` = link 1 at offset 0 ... link 8 at offset 14. In each /31 the leaf (ACI) end is the even
address, the core end the odd one. The rest of `192.168.19.0/24` is unused and stays reserved to this tenant (a second peering block, a
firewall pair, etc.). Other Cisco Live decades: 10 = BRKDCN-2984, 20 = BRKDCN-2959, 30 = TECDCN-2491. Keep-out: 0 (dCloud vPod), 80, 150.

### 2.2 Peering links (`192.168.19.0/28`)

Cabling is the same for every tenant (checked against the live cores): leaf port 7 and 8 go to core `Ethernet1/7` and `Ethernet1/8` as shown. New last octet = old last octet - 56.

| # | /31 (new) | ACI leaf port | Leaf IP new (old) | Core switch and port | Core IP new (old) |
| --- | --- | --- | --- | --- | --- |
| 1 | 192.168.19.0/31 | 1101 eth1/7 | `192.168.19.0` (10.237.97.56) | L12-C93180YC-FX-01 Eth1/7.13 | `192.168.19.1` (10.237.97.57) |
| 2 | 192.168.19.2/31 | 1101 eth1/8 | `192.168.19.2` (10.237.97.58) | L12-C93180YC-FX-02 Eth1/8.13 | `192.168.19.3` (10.237.97.59) |
| 3 | 192.168.19.4/31 | 1102 eth1/7 | `192.168.19.4` (10.237.97.60) | L12-C93180YC-FX-02 Eth1/7.13 | `192.168.19.5` (10.237.97.61) |
| 4 | 192.168.19.6/31 | 1102 eth1/8 | `192.168.19.6` (10.237.97.62) | L12-C93180YC-FX-01 Eth1/8.13 | `192.168.19.7` (10.237.97.63) |
| 5 | 192.168.19.8/31 | 2101 eth1/7 | `192.168.19.8` (10.237.97.64) | L13-C93180YC-FX-01 Eth1/7.13 | `192.168.19.9` (10.237.97.65) |
| 6 | 192.168.19.10/31 | 2101 eth1/8 | `192.168.19.10` (10.237.97.66) | L13-C93180YC-FX-02 Eth1/8.13 | `192.168.19.11` (10.237.97.67) |
| 7 | 192.168.19.12/31 | 2102 eth1/7 | `192.168.19.12` (10.237.97.68) | L13-C93180YC-FX-02 Eth1/7.13 | `192.168.19.13` (10.237.97.69) |
| 8 | 192.168.19.14/31 | 2102 eth1/8 | `192.168.19.14` (10.237.97.70) | L13-C93180YC-FX-01 Eth1/8.13 | `192.168.19.15` (10.237.97.71) |

### 2.3 Per core switch

| Core switch | Sub-interface | Description | Old address | New address |
| --- | --- | --- | --- | --- |
| L12-C93180YC-FX-01 | Ethernet1/7.13 | aci-dev-01 1101/1/7.13 | 10.237.97.57/31 | `192.168.19.1/31` |
| L12-C93180YC-FX-01 | Ethernet1/8.13 | aci-dev-01 1102/1/8.13 | 10.237.97.63/31 | `192.168.19.7/31` |
| L12-C93180YC-FX-02 | Ethernet1/7.13 | aci-dev-01 1102/1/7.13 | 10.237.97.61/31 | `192.168.19.5/31` |
| L12-C93180YC-FX-02 | Ethernet1/8.13 | aci-dev-01 1101/1/8.13 | 10.237.97.59/31 | `192.168.19.3/31` |
| L13-C93180YC-FX-01 | Ethernet1/7.13 | aci-dev-01 2101/1/7.13 | 10.237.97.65/31 | `192.168.19.9/31` |
| L13-C93180YC-FX-01 | Ethernet1/8.13 | aci-dev-01 2102/1/8.13 | 10.237.97.71/31 | `192.168.19.15/31` |
| L13-C93180YC-FX-02 | Ethernet1/7.13 | aci-dev-01 2102/1/7.13 | 10.237.97.69/31 | `192.168.19.13/31` |
| L13-C93180YC-FX-02 | Ethernet1/8.13 | aci-dev-01 2101/1/8.13 | 10.237.97.67/31 | `192.168.19.11/31` |

All masks stay /31. The core NAT-redirect (`redirect-to-nat-gateway`) and exemption ACLs match `192.168.0.0/16` as a whole (checked on the cores), so the new addresses need **no ACL change**; BGP and BFD run between loopbacks, which are exempt.

### 2.4 Router IDs and BGP sessions (unchanged)

| Core switch | Core loopback0 | Peers (ACI leaf loopbacks, AS 64804) |
| --- | --- | --- |
| L12-C93180YC-FX-01 | 12.0.0.3 | 110.1.4.11 (1101), 110.2.4.11 (1102) |
| L12-C93180YC-FX-02 | 12.0.0.4 | 110.1.4.11 (1101), 110.2.4.11 (1102) |
| L13-C93180YC-FX-01 | 13.0.0.3 | 210.1.4.11 (2101), 210.2.4.11 (2102) |
| L13-C93180YC-FX-02 | 13.0.0.4 | 210.1.4.11 (2101), 210.2.4.11 (2102) |

## 3. Changes and order of execution

| Step | System | Change | State |
| --- | --- | --- | --- |
| 0 | all | Pre-checks (section 4) | **done** 1 Nov |
| 1 | Core FX switches x4 | the 8 sub-interface addresses, pod by pod (`te_readdress.py`, core only) | **done** 1 Nov, no BGP session reset |
| 2 | Core FX switches x4 | `bfd` under the 8 neighbours (they were Idle, so nothing could drop) | **done** 1 Nov |
| 3 | Configuration files | L3Out with `bfd: true` and the public leaks in the 7 versions (section 6) | **done** 1 Nov |
| 4 | APIC | `terraform apply` of version 11 (the deployed version): L3Out + OSPF policy + leaks | **done** 1 Nov (section 6.3 for the 9 objects that fail for an unrelated reason) |
| 5 | Core FX switches L13 | `ip router ospf core area 0.0.0.0` and `ip ospf network point-to-point` on the four `.13` sub-interfaces (missing) | **done** 1 Nov |
| 6 | Docs and files | regenerate `core-routers/*.ios`, DNS, route filter, notes (section 7) | **done**, except the NetBox CSVs |
| 7 | NetBox | `add`, `cutover` | **done** 1 Nov; `release` after the soak (**open**) |

## 4. Pre-checks

All passed on 1 Nov 2026 before any change: no route and no APIC object (subnet, L3Out path, BGP peer) in `192.168.19.x`; `tn-containers` exists only as a template file and is not deployed; the cores had the old addresses and 8 Idle sessions; backups and checkpoints taken (P6).

| # | Check | How | Expected |
| --- | --- | --- | --- |
| P1 | The new /28 is free | NetBox `add` dry run; on each core `show ip route vrf core 192.168.19.0/24 longer-prefixes` | NetBox: no objects of another tenant; cores: no route |
| P2 | **`tn-containers` uses `192.168.19.0/24`** (route-match prefix on its L3Out in `tn-containers/tn-containers.json`) | confirm that tenant is not deployed, or does not advertise `192.168.19.0/24`, into `vrf core`; `show bgp vrf core ipv4 unicast 192.168.19.0/24` on the cores | no such route. If it is live, either move that tenant or put the 2984 peering in another /24 of decade 10 (`PROFILES` in both scripts) before any change |
| P3 | Old addresses and cabling as in section 2.2 | `te_readdress.py --tenant BRKDCN-2984 status` (read-only) | 8 x old addresses |
| P4 | Sub-interface `.13` exists on all four cores | `show running-config interface | include "\.13"` | present, with the old addresses |
| P5 | BGP baseline | `show bgp vrf core ipv4 unicast summary` on the four cores | the 8 `110.x.4.11` / `210.x.4.11` neighbours Idle (as today); every other session Established, saved |
| P6 | Config backup and checkpoint | save `show running-config` of the four FX under `core/bfd-rollout/backups/pre-brkdcn-2984-readdress/`; `checkpoint brkdcn-2984-readdress-<date>` on each | saved |

## 5. Execution

Tools live in `cisco/uktme-lab/core/bfd-rollout/` (all dry-run by default; `--apply` goes before the subcommand). APIC login is read in memory from this tenant's `terraform.tfvars` (`--tfvars`), nothing is written; the self-signed APIC certificate is pinned with `--cafile`.

### 5.1 Re-address the links

```bash
python3 te_readdress.py --tenant BRKDCN-2984 run                    # dry run: lists the 8 changes
python3 te_readdress.py --tenant BRKDCN-2984 --apply run pod1
python3 te_readdress.py --tenant BRKDCN-2984 --apply run pod2
```

Per link the script checks the old core address, changes `ip address` on the sub-interface, then checks that no BGP session anywhere has reset.
OSPF and ping checks are skipped because there is no ACI end. On any failure that link is put back and the run stops. Then `copy running-config startup-config` on the four FX.
Rollback: `te_readdress.py --tenant BRKDCN-2984 --apply rollback`, or the NX-OS checkpoint.

### 5.2 BFD

BFD is enabled on both ends: `bfd: true` on the four APIC BGP peers in every version (`peerCtrl = bfd`) and `bfd` under the eight core neighbours (`neighbor <leaf loopback>` / `bfd`).
It was added on the cores first, while the sessions were Idle, so no session could drop; the APIC end came with the L3Out. `fx_aci_bfd.py` has a `BRKDCN-2984` profile for later `step` / `unbind`.

Result (1 Nov 2026): BFD multihop 300 ms x 3, **8 of 8 sessions Up** on the cores and in the APIC (leaf loopback to core loopback).

## 6. Configuration files

### 6.1 What every version now contains

Versions 1, 2, 3, 4, 5, 10 and 11 in `data/tenant/` each got the same three additions (and nothing else; every original file is recovered exactly when they are removed):

1. `policies.ospf_interface_policies`: `OSPF_p2p` (point-to-point, 10 s / 40 s, advertise subnet).
2. `l3outs`: `vrf-01-bgp-to-core` in `vrf-01`, routed domain `BRKDCN-2984.vrf-01`, OSPF area 0 and loopback-to-loopback eBGP (AS 64804 to 64800, `ttl: 2`, `bfd: true`), the eight /31 links in `192.168.19.0/28` on VLAN 13 (ports 7 and 8 of leaves 1101, 1102, 2101, 2102) and the external EPG `all-ext-subnets` (0.0.0.0/0 with shared route control, plus 0.0.0.0/1 and 128.0.0.0/1 for shared security). The structure is the one used by BRKDCN-2959 version 16.
3. The three leaks `192.168.10-12.0/24` from `vrf-02` to `vrf-01` are now `public: true`, so the workload subnets are advertised through the L3Out. `vrf-01` already leaked 0.0.0.0/0 into `vrf-02`, so the tenant also learns the default route.

The L3Out is routing only: the external EPG has no contracts, because none of these versions had external connectivity before and each version uses a different security model. Add the contracts you want to demonstrate to the external EPG per version. Contracts that must work between `vrf-01` (external EPG) and `vrf-02` (workloads) need `scope: tenant` or `global`.

`blueprints/` and `excluded/` are for another tenant (`demo`, `192.168.150-156`) and were not changed.

Pod 1 is shown; pod 2 is the same with nodes 2101 / 2102, router IDs `210.1.4.1` / `210.2.4.1`, loopbacks `210.1.4.11` / `210.2.4.11`, peers `13.0.0.3` / `13.0.0.4` and links 5 to 8 (`192.168.19.8` to `.14`):

```yaml
l3outs:
  - name: vrf-01-bgp-to-core
    domain: BRKDCN-2984.vrf-01
    ospf: {area: backbone, area_type: regular}
    node_profiles:
      - name: border-leafs-pod-1
        nodes:
          - {node_id: 1101, pod_id: 1, router_id: 110.1.4.1, router_id_as_loopback: false, loopbacks: [110.1.4.11]}
          - {node_id: 1102, pod_id: 1, router_id: 110.2.4.1, router_id_as_loopback: false, loopbacks: [110.2.4.11]}
        bgp_peers:
          - {ip: 12.0.0.3, remote_as: 64800, local_as: 64804, ttl: 2, bfd: true}   # plus the attributes in the files
          - {ip: 12.0.0.4, remote_as: 64800, local_as: 64804, ttl: 2, bfd: true}
        interface_profiles:
          - name: leaf-1101-eth7.13
            interfaces: [{node_id: 1101, port: 7, vlan: 13, svi: false, ip: 192.168.19.0/31, mtu: inherit}]
            ospf: {policy: OSPF_p2p}
          # eth8 192.168.19.2/31, 1102 eth7 .4/31, 1102 eth8 .6/31
```

### 6.2 Checks

| Check | Result |
| --- | --- |
| YAML parses; each file differs from its original only by the additions in 6.1 | all 7 |
| The L3Out is identical in all 7 versions; same keys as BRKDCN-2959 version 16 (apart from contracts) | yes |
| `terraform plan` per version (module `netascode/nac-aci/aci` 1.2.0, as pinned in this tenant) | no errors in any; the L3Out and 4 BFD peers appear in each |
| Applied version 11, then `plan` | the L3Out part has no differences; only the 9 objects in 6.3 remain |
| APIC | 8 of 8 BGP Established, 8 of 8 BFD Up, no faults on the tenant |
| Cores | 8 of 8 BGP Established, 8 of 8 BFD Up, OSPF FULL on all 8 links, 3 workload routes on every core |
| `te_readdress.py --tenant BRKDCN-2984 status` | core and APIC addresses equal on all 8 links, OSPF FULL |

Switching versions: the other six versions plan with no errors; their destroys and adds are only the differences from the deployed version 11 (EPGs, ESGs, contracts), never the L3Out, VRFs or OSPF.

### 6.3 Findings during the change

| # | Finding | State |
| --- | --- | --- |
| 1 | The four L13 `.13` sub-interfaces had **no OSPF** (`ip router ospf core area 0.0.0.0`, `ip ospf network point-to-point`), unlike the L12 cores and unlike `.12`. It only matters once the ACI end exists: without OSPF the leaf loopbacks are not reachable and the multihop BGP stays down. | **fixed** on the cores; the regenerated `core-routers/L13-*.ios` files show it |
| 2 | **Versions 10 and 11 cannot be applied cleanly (pre-existing).** They give the three workload EPGs provider/consumer contracts and also select the same EPGs into ESGs. ACI rejects contracts on an EPG that an ESG selects ("Security must be configured on the fvESg"), so 9 relations (`fvRsProv` / `fvRsCons`) fail on every apply. The plan showed the same 9 before this change. | **open**: move those contracts to the ESGs of the same names, or remove them from the EPGs in versions 10 and 11 |
| 3 | `192.168.10-12` are now advertised into `vrf core`. `tn-rwhitear` had the same prefixes in its files; at the time of the change no core carried a route for them. That tenant was moved to `10.5.96.0/21` in its files on 1 Nov 2026 (not deployed), so the overlap is gone. | resolved |
| 4 | Both `-FX-02` cores (`L12-FX-02`, `L13-FX-02`) have no `ip policy route-map redirect-to-nat-gateway` on any tenant sub-interface (`.12` and `.13`), while both `-FX-01` cores have it on all of them. This is the same for every tenant and was not touched. | noted, unchanged |

## 7. NetBox and documentation

**NetBox was updated on 1 Nov 2026** with the commands below (dry run first, token in the environment only, NetBox certificate pinned): `add` created 26 objects (the `192.168.19.0/24` container, the `/28`, 8 x /31 prefixes, 16 addresses) and `cutover` made them `active` and the old `10.237.97.56-71` addresses `deprecated`. A re-run of both reports no changes. Only `release` is left, after the soak.

```bash
export NETBOX_URL=https://netbox.uktme.cisco.com      # NETBOX_TOKEN in the environment, never in a file
cd cisco/uktme-lab/netbox/scripts
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2984 add --cafile <lab-ca>.pem           # dry run
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2984 add --cafile <lab-ca>.pem --apply
#   later: cutover (after the network change), release (after the soak); revert undoes cutover
```

| Stage | New objects | Old objects (`10.237.97.56`...) |
| --- | --- | --- |
| `add` | refuses if anything else is in `192.168.19.0/24`; creates `192.168.19.0/24` (container), `192.168.19.0/28`, the 8 /31 prefixes and 16 addresses, all `reserved` (ACI end in `BRKDCN-2984:vrf-01`, core end in `core`; interface assignment and tags copied from the old address) | untouched |
| `cutover` | `active` | `deprecated`, comment names the replacement |
| `release` | unchanged | deleted; refuses unless every new object is `active` |
| `revert` | back to `reserved` | back to `active` |

The profile assumes the VRFs `BRKDCN-2984:vrf-01`, `core` and `core-to-BRKDCN-2984:vrf-01` and exits if the tenant or `core` is missing (override with `--vrf-outside` / `--vrf-peer`).
Only objects of tenant BRKDCN-2984 (or with no tenant) are moved or deleted.

After the change (same day unless noted):

| # | Action |
| --- | --- |
| 1 | **Done.** The four `Cisco Live - BRKDCN-2984/core-routers/L1x-C93180YC-FX-0x.ios` files are generated from the live cores: new addresses, OSPF on every link, `bfd` under every neighbour |
| 2 | **Done in the repo, not deployed.** `dnsmasq/hosts*` and `interfaces.csv` use the new addresses (8 lines per hosts file and in the CSV). **Open:** the records `r35` / `r36` `-tor` / `-ts` in `a-records.txt` / `.csv` sit on live peering addresses (`10.237.97.58/59/66/67`): confirm stale and remove (not touched) |
| 3 | **Done** for `core/route-filtering.ios` (now `192.168.19.0/29` and `.8/29`; the list is not applied on any core). **Open:** `netbox/import-data/prefixes.csv`, `prefixes-review.csv` and `ip-addresses.csv` still hold the old `10.237.97.56-71` rows: update them together with the NetBox step, otherwise a re-import recreates the old objects |
| 4 | **Done** in `subnets-and-router-id-notes.md` |
| 5 | NetBox `add` + `cutover` **done**; after a soak (suggest 1 week) `release` (**open**) |

## 8. Core switch change (per FX)

Per FX (example L12-C93180YC-FX-01; the full live configuration is in `core-routers/`):

```
interface Ethernet1/7.13
  ip address 192.168.19.1/31   ! was 10.237.97.57/31

interface Ethernet1/8.13
  ip address 192.168.19.7/31   ! was 10.237.97.63/31

router bgp 64800
  vrf core
    neighbor 110.1.4.11
      bfd                      ! added
    neighbor 110.2.4.11
      bfd                      ! added
```

On the two L13 cores the four `.13` sub-interfaces also got `ip ospf network point-to-point` and `ip router ospf core area 0.0.0.0` (section 6.3, finding 1).
Per-switch addresses are in section 2.3. `te_readdress.py` applied the addresses one link at a time.

## 9. Rollback

| Layer | Rollback |
| --- | --- |
| BFD | `fx_aci_bfd.py --tenant BRKDCN-2984 --apply unbind-all` (removes `bfd` on the cores) and `bfd: false` on the 4 peers in every version, then `terraform apply`. BFD on one end only drops BGP, so change both ends in one window |
| L3Out | remove the `l3outs` block and the OSPF policy from the version in use (and `public: true` from the leaks), `terraform plan` to check, then `apply`. The cores need nothing: their neighbours simply go Idle again |
| Links | `te_readdress.py --tenant BRKDCN-2984 ... --apply rollback` (per link; moves the core and the APIC address back, and the data files must then be reversed too: new last octet n -> `10.237.97.56` + n). Break-glass: `rollback to checkpoint brkdcn-2984-readdress-20261101` on each FX (this also removes `bfd` and the L13 OSPF lines) |
| NetBox | `revert` (undoes `cutover`); `release` is not undone, so run it only after the soak |

## 10. Risks and open points

| # | Risk | Mitigation |
| --- | --- | --- |
| 1 | Versions 10 and 11 fail to apply 9 EPG contract relations (section 6.3, finding 2) | open: move the contracts to the ESGs |
| 2 | BFD on one end only drops BGP | both ends were set together (cores first while Idle, APIC with the L3Out); every version has `bfd: true` |
| 3 | A `terraform apply` of another version destroys and creates EPGs, ESGs and contracts | the L3Out, VRFs and OSPF policy are in every version, so they are never destroyed by switching versions |
| 4 | `192.168.10-12` also appear in `tn-rwhitear`'s files | resolved: that tenant was moved to `10.5.96.0/21` in its files on 1 Nov 2026 (not deployed) |
| 5 | The `netbox/import-data` CSVs still hold the old rows, so a re-import would recreate the old objects | update the CSV rows (section 7, item 3) |
| 6 | Old `/29`s reused too early | only run `release` after the soak |
| 7 | The external EPG has no contracts, so no traffic is allowed between outside and the workloads | by design for now; add the contracts per version |
| 8 | `terraform.tfvars` in `data/tenant/` (git-ignored) holds the APIC login in clear text | keep it out of git; consider environment variables (`TF_VAR_apic_password`) |
