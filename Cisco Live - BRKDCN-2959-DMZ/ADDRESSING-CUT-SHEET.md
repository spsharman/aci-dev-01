# Cut sheet - addressing and firewall peering - BRKDCN-2959-DMZ (Cisco Live demo)

Scheme: [../CISCO-LIVE-ADDRESSING.md](../CISCO-LIVE-ADDRESSING.md). Status: **plan only (1 Nov 2026). Nothing has been changed**: not the data files, the APIC,
the firewalls, the cores or NetBox. The data files in this folder still carry the old `10.237.99.80/28` addresses and must not be edited until the window is scheduled
(section 6 gives the exact, scripted edit).

| Layer | State |
| --- | --- |
| Configuration versions in `data/` | **unchanged** (plan only). 8 of the 13 versions carry the peering segment (section 6) |
| Firewalls (FMC) | not changed. Interfaces and OSPF live in FMC, outside this repo |
| APIC | not changed |
| Core FX switches | nothing to change: they do not refer to this segment (checked 1 Nov) |
| NetBox | not applied (needs a token). The script has a "map" profile for this tenant |

## 1. Summary

| Item | Value |
| --- | --- |
| ACI tenant / VRF | `BRKDCN-2959-DMZ` / `vrf-01` |
| Decade | **10** in the `172.16` space: workloads `172.16.10-12.0/24`, peering at the end of the decade in `172.16.19.0/24`. The DMZ deliberately stays in `172.16.x.x` to keep it completely separate from the other Cisco Live tenants, which use `192.168.x.x` |
| L3Out | `BRKDCN-2959-DMZ.vrf-01-ospf-peering`: OSPF area 0 **floating SVI on VLAN 3000** (physical domains `hx-dev-01-vds-02` and `ucsc-c220m3-vds-01`) between the four border leaves and the firewalls (FTDv) |
| Shape | **one shared /28 segment**, not /31 links, and **no BGP**: so there is no core peering and BFD does not apply (the OSPF policy keeps `bfd: false`) |
| Change | `10.237.99.80/28` -> **`172.16.19.0/28`** (16 addresses) |
| Frees | `10.237.99.80/28` in the corporate-reachable `10.237.96.0/21` |
| Not changed | workloads `172.16.10-12.0/24` (bridge domains, EPGs, firewalls as gateways), VLAN 3000, OSPF area |

## 2. Address plan

### 2.1 172.16.10.0 - 172.16.19.0

| Prefix | Use | State |
| --- | --- | --- |
| 172.16.10.0/24 - 172.16.12.0/24 | workload subnets | already in use; **no change** |
| 172.16.13.0/24 | **not free for the DMZ**: the NAT L3Out `vrf-02-nat-subnets` of BRKDCN-2959 versions 18-20 uses `172.16.13.x` /31 links to the NAT gateway | leave alone |
| 172.16.14.0/24 - 172.16.18.0/24 | spare | none |
| **172.16.19.0/24** | **peering container** (`172.16.19.0/28` used, rest spare) | floating-SVI segment |

`172.16.19.x` is unused anywhere in the repos (checked 1 Nov: the third octets in use are 0-3, 10-13, 100 and 239).

### 2.2 Segment `172.16.19.0/28` (shared by leaves and firewalls)

Rule: new last octet = old last octet - 80. All masks stay /28.

| Role | Old (`10.237.99.x`) | New (`172.16.19.x`) |
| --- | --- | --- |
| segment | `.80/28` | `.0/28` |
| leaf 1101 SVI | .81 | `.1` |
| leaf 1102 SVI | .82 | `.2` |
| leaf 2101 SVI | .83 | `.3` |
| leaf 2102 SVI | .84 | `.4` |
| floating IP (all 4 leaves) | .85 | `.5` |
| secondary (shared) IP | .86 | `.6` |
| FTDv-01/02 HA pair (firewall interface; PBR destination in versions 09 and 10) | .87 | `.7` |
| FTDv-03/04 HA pair (in NetBox) | .88 | `.8` |
| spare | .89 - .94 | `.9` - `.14` |
| broadcast | .95 | `.15` |

The new addresses also keep the pattern of the other tenants: first addresses are the leaves, then the floating and shared addresses, then the firewalls.

## 3. Considerations

| # | Point |
| --- | --- |
| 1 | **Not hitless.** The floating SVI address is part of the APIC object key, so Terraform replaces the floating-IP and dynamic-path objects (destroy and create) and updates the SVI addresses. The OSPF adjacencies between the leaves and the firewalls drop and re-form. Plan for a short DMZ outage |
| 2 | **The firewalls change at the same time.** The FTDv interface addresses (`.87`, `.88` old) and their OSPF network statements live in FMC, outside this repo. Both sides cannot hold old and new, so both change in one window. The PBR destination `.87` in versions 09 and 10 follows the firewall address |
| 3 | **BFD does not apply.** No BGP, no core peering; OSPF to the firewalls with `bfd: false`. The BFD work in the other tenants concerns their BGP sessions to the cores |
| 4 | **Workloads untouched.** `172.16.10-12.0/24` stay as they are |
| 5 | **Version in use.** `main.tf` loads version 02 today; it already shows existing drift (1 add / 12 change) that is the same before and after |
| 6 | **Core policy.** The NAT-redirect and exemption ACLs match `172.16.0.0/12` as a whole, so `172.16.19.x` needs no ACL change. Nothing on the 10 cores refers to the old segment and there are no DNS records for it (checked 1 Nov) |

## 4. Changes and order of execution

| Step | System | Change | State |
| --- | --- | --- | --- |
| 0 | all | Preparation (section 5, Phase 0) | open |
| 1 | NetBox | `add`: new objects `reserved` | open |
| 2 | Repo | apply the scripted address edit to the 8 versions (section 6) | open - **not done, plan only** |
| 3 | FMC + APIC | firewall interfaces/OSPF and `terraform apply`, one window | open |
| 4 | NetBox | `cutover` | open |
| 5 | Docs and files | CSV rows, notes | open |
| 6 | NetBox | after a soak: `release`, which frees `10.237.99.80/28` | open |

## 5. Plan

### Phase 0 - prepare (no impact)

| # | Action |
| --- | --- |
| 0.1 | NetBox stage `add` (section 7): new objects `reserved`, old untouched. It stops if `172.16.19.0/24` is not free |
| 0.2 | Export the current firewall configuration from FMC and prepare the FTDv interface and OSPF change for the new addresses (`.7` / `.8` and the OSPF network `172.16.19.0/28`) |
| 0.3 | Copy `terraform.tfstate` to `terraform.tfstate.pre-ip-reclaim.backup`; take an APIC snapshot of tenant `BRKDCN-2959-DMZ` |
| 0.4 | `terraform plan` in this folder on the unchanged files (existing drift only: 1 add / 12 change / 0 destroy for version 02) |

### Phase 1 - one window: APIC and firewalls together

1. Apply the scripted edit of section 6 to the data files; check `terraform plan` shows only the changes in section 6.2.
2. Deploy the FMC change for the FTDv interface addresses and OSPF network (new addresses live on the firewalls).
3. `terraform apply` in this folder (floating SVI `172.16.19.5/28`, leaf SVIs `.1` - `.4`, secondary `.6`). Do the firewall deploy and the apply back to back.
4. Verify: `show ip ospf neighbors` on the firewalls and the leaf OSPF neighbours are FULL on `172.16.19.0/28`; the L3Out `BRKDCN-2959-DMZ.vrf-01-ospf-peering` shows no faults; for versions 09 and 10 the PBR destination `.7` is healthy; a workload in `172.16.10.0/24` reaches the fabric and the outside through the firewall.
5. **Rollback:** FMC revert to the exported configuration and reverse the data edit (section 6.3), `terraform apply` (the old addresses stay in NetBox until `release`).

### Phase 2 - NetBox and documentation

| # | Action | When |
| --- | --- | --- |
| 2.1 | NetBox stage `cutover`: new objects `active`, old `deprecated` | right after Phase 1 verifies |
| 2.2 | Remove the old rows from `netbox/import-data/prefixes*.csv` (`10.237.99.80/28`) and `ip-addresses.csv` (`10.237.99.81` - `.88`) so a re-import does not recreate them | same day |
| 2.3 | After a soak (suggest 1 week): NetBox stage `release` frees `10.237.99.80/28` | after the soak |
| 2.4 | Add the scheme and `172.16.19.0/28` to `subnets-and-router-id-notes.md` | with 2.2 |

## 6. Configuration versions

### 6.1 Versions

Plan only: **no data file has been edited.**

| Versions | Peering segment in the file | Change at the window |
| --- | --- | --- |
| 01, 02, 03, 04, 08, 09, 10, 11 | Yes | `10.237.99.81-86` -> `172.16.19.1-6` (SVI `ip`, `ip_shared`, `floating_ip`) and, in 09 and 10, the PBR destination `10.237.99.87` -> `172.16.19.7` |
| 05, 06, 07, 12 (v1, v2) | No | none needed |

The edit is a one-line, one-for-one address replacement (every changed line is an address line: 40 `ip`, 40 `ip_shared`, 24 `floating_ip`, 2 PBR destinations in the 8 versions). Tested on a scratch copy on 1 Nov: exactly 106 lines change, no old address is left, all files still parse, and the reverse edit (6.3) restores them byte for byte. Nothing in the repo was touched:

```bash
cd "Cisco Live - BRKDCN-2959-DMZ/data"
perl -pi -e 's/\b10\.237\.99\.(\d+)\b/($1>=80 && $1<=95) ? "172.16.19.".($1-80) : $&/ge' *.nac.yaml
rg "10\.237\.99\.(8|9)" .          # must return nothing
```

### 6.2 `terraform plan` against the live APIC (active version 02, measured 1 Nov with a trial address; the shape does not depend on the value)

| | Plan |
| --- | --- |
| original file | 1 to add, 12 to change, 0 to destroy (existing drift) |
| edited file | 9 to add, 12 to change, 8 to destroy |

The difference is 4 floating-IP objects and 4 dynamic-path attachments replaced (their keys contain the floating address), plus the SVI and secondary addresses updated in place. Nothing else changes.

### 6.3 Reverse the edit

```bash
perl -pi -e 's/\b172\.16\.19\.(\d+)\b/($1<=15) ? "10.237.99.".($1+80) : $&/ge' *.nac.yaml
```

or `git checkout` the data files.

### 6.4 Other places that mention the old addresses

| File | What |
| --- | --- |
| `netbox/import-data/prefixes.csv`, `prefixes-review.csv`, `ip-addresses.csv` (from `10.237.99.0.xlsx`) | old `10.237.99.80/28` rows (2.2) |
| `core/new-core/*`, `core/old-core/*`, backups | historical, leave |
| firewall configuration (FMC) | Phase 0.2 and 1 |

## 7. NetBox

NetBox is not reachable from the tooling session. The script has a **map mode** for this tenant: every old address in `10.237.99.80/28` moves to the same offset in `172.16.19.0/28`, keeping its description and DNS name. Tested on an in-memory fake (dry-run `add`, nothing written). Dry run first, token in the environment only.

```bash
export NETBOX_URL=https://netbox.uktme.cisco.com      # NETBOX_TOKEN in the environment, never in a file
cd cisco/uktme-lab/netbox/scripts
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2959-DMZ add --cafile <lab-ca>.pem           # dry run
python3 netbox_tech_elevate_readdress.py --tenant BRKDCN-2959-DMZ add --cafile <lab-ca>.pem --apply
#   later: cutover (after Phase 1), release (after the soak); revert undoes cutover
```

`add` refuses if anything else is in `172.16.19.0/24`, creates it as a container (VRF `core`), the `172.16.19.0/28` prefix and one address per old address (`.1` - `.8`), all `reserved`; `cutover` makes them `active` and the old ones `deprecated`; `release` deletes the old objects and frees `10.237.99.80/28`. It exits if the tenant `BRKDCN-2959-DMZ` or VRF `core` is missing, and only touches objects of that tenant or with no tenant.

## 8. Rollback

| Layer | Rollback |
| --- | --- |
| Firewalls | FMC revert to the exported configuration (Phase 0.2) |
| Data files | section 6.3 (reverse edit) or `git checkout`, then `terraform apply` |
| NetBox | `revert` (undoes `cutover`); `release` is not undone, so run it only after the soak |

## 9. Risks and open points

| # | Risk | Mitigation |
| --- | --- | --- |
| 1 | DMZ outage while the two sides are out of step | one window, FMC change prepared and exported first, rollback is the reverse |
| 2 | A `terraform apply` of an edited version before the window changes only the APIC side | the data files are not edited until the window (plan only) |
| 3 | The PBR destination in versions 09 and 10 points at an address the firewall does not have | change the FTDv interface first (Phase 1 step 2) and check the redirect health |
| 4 | `172.16.19.0/24` already used | the NetBox `add` stage refuses; pick another /24 and change `PROFILES` and this sheet together |
| 5 | NetBox re-import recreates the old objects | Phase 2.2 |
| 6 | The `terraform plan` numbers above came from a trial address | re-run `terraform plan` after the edit (Phase 1 step 1) and compare with section 6.2 |
