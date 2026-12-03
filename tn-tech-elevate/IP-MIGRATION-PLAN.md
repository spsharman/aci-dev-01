# tech-elevate: reclaim the core peering /31s from 10.237.97.96/28

Status (31 Oct 2026): **Phase 1 executed.** All 8 /31s are on `10.5.7.0/28` on the 4 FX cores (saved) and the APIC,
every OSPF adjacency is FULL on the new addresses, and no BGP session reset. BFD was applied straight afterwards on the 8
FX to leaf-loopback BGP sessions (all Up, saved). Done in each configuration version: the 8 addresses and `bfd: true` on the
4 `12.0.0.3/.4`, `13.0.0.3/.4` peers (28 versions). **NetBox:** stage `add` done (new objects `reserved`); stage `cutover`
(new `active`, old `deprecated`) still to run, then `release` after the soak.

How it was done: `core/bfd-rollout/te_readdress.py` changed one link at a time (core sub-interface and APIC
`l3extRsPathL3OutAtt.addr` in the same second, about 5 s to OSPF FULL, ping and a BGP reset check after each link, auto-revert on
any failure), then `core/bfd-rollout/fx_aci_bfd.py --tenant tech-elevate` bound BFD one FX at a time with both ends set
together. BFD was applied after the IP change, not during it, so a failure could be attributed to one change. Safety nets:
`core/bfd-rollout/backups/pre-te-readdress/` (running-configs), NX-OS checkpoint `te-readdress-202610312205` on each FX and
`Network-as-Code/terraform.tfstate.pre-ip-reclaim.backup`. `terraform plan` now shows no address or BFD difference (only 9
unrelated cosmetic items: `tcpRules` on 8 filters and the tenant description).

Scope: only the 8 x /31 L3Out peering links between the border leaves and the core FX switches (VLAN 14, 16 addresses).
They move from `10.237.97.96/28` into the tenant block, which frees that /28 (16 addresses) in the corporate-reachable
`10.237.96.0/21`. **Out of scope and unchanged:** the K8s node SVI `10.237.97.224/28` (VLAN 54), the LoadBalancer VIPs
`10.237.99.72/29`, the ESGs, route-maps and leaks that refer to them, and `10.237.97.133` (shared-services DHCP).

## 1. New addresses

Tenant block: `10.5.0.0/21` (`subnets-and-router-id-notes.md`). Workloads use `10.5.0.0/24` - `10.5.2.0/24`. Same pattern
as TECDCN-2491, where the last /24 of the /21 (`10.5.47.0/24`) holds the /31 peering links: the links go in
**`10.5.7.0/28`**, the first /28 of `10.5.7.0/24`. Nothing uses `10.5.7.x` today (checked in every data file,
`dhcpd.conf`, the core backups and the NAT route-map). The rest of `10.5.7.0/24` stays spare.

Rule: new last octet = old last octet - 96 (leaf end even, core end odd). Cabling is identical to TECDCN-2491 and to the
live cores (28 Oct backup).

| # | Leaf port | Core port | Old leaf / core (`10.237.97.x`) | New leaf / core (`10.5.7.x`) |
| --- | --- | --- | --- | --- |
| 1 | 1101 eth1/7 | L12-FX-01 Eth1/7.14 | .96 / .97 | `.0` / `.1` |
| 2 | 1101 eth1/8 | L12-FX-02 Eth1/8.14 | .98 / .99 | `.2` / `.3` |
| 3 | 1102 eth1/7 | L12-FX-02 Eth1/7.14 | .100 / .101 | `.4` / `.5` |
| 4 | 1102 eth1/8 | L12-FX-01 Eth1/8.14 | .102 / .103 | `.6` / `.7` |
| 5 | 2101 eth1/7 | L13-FX-01 Eth1/7.14 | .104 / .105 | `.8` / `.9` |
| 6 | 2101 eth1/8 | L13-FX-02 Eth1/8.14 | .106 / .107 | `.10` / `.11` |
| 7 | 2102 eth1/7 | L13-FX-02 Eth1/7.14 | .108 / .109 | `.12` / `.13` |
| 8 | 2102 eth1/8 | L13-FX-01 Eth1/8.14 | .110 / .111 | `.14` / `.15` |

All masks are /31. Only OSPF area 0 runs on these links: BGP between the cores (AS 64800) and the leaves (AS 64805) is
loopback to loopback (`110.x.8.11` / `210.x.8.11`, multihop), so **no BGP neighbour statement changes**. K8s traffic
(VLAN 54 SVI, Cilium BGP, VIPs) does not use these /31s and is not affected, except for the brief OSPF re-convergence
described below.

## 2. Considerations

| # | Point |
| --- | --- |
| 1 | **Impact.** Each link is down from the moment one end changes until both ends match. BFD is not configured: OSPF dead is 40 s. The loopback BGP sessions (hold 180 s by default) should stay Established if the link is back in time. A link flap drops the ECMP share of traffic on that link |
| 2 | **Pod by pod.** Pod 1 (links 1-4, cores L12) first, verify, then pod 2 (links 5-8, cores L13). The other pod's border leaves keep carrying the tenant while one pod is changed |
| 3 | **Corporate reach.** Not affected: the /31s are not used from corporate and the old /28 was only reachable through the `10.237.96.0/21` aggregate. The new `10.5.7.0/28` is inside `10.5.0.0/21`, which the L3Out already exports (`match-bridge-domain-subnets` is `10.5.0.0/21`, aggregate), exactly as the `10.5.0.0/24` - `10.5.2.0/24` subnets are today |
| 4 | **Window.** Short (suggest 30 minutes for both pods). BFD stays out of this change |

## 3. Plan

### Phase 0 - prepare (no impact; can start now)

| # | Action |
| --- | --- |
| 0.1 | NetBox stage `add`: new addresses and prefixes with status `reserved`, old objects untouched (section 5) |
| 0.2 | Back up the four cores (`core/backups` / `core/backup_switches.py`), save baselines: `show ip ospf neighbors vrf core`, `show bgp vrf core ipv4 unicast summary`, `show ip route vrf core 10.237.97.96/28 longer-prefixes` |
| 0.3 | `terraform plan` in `Network-as-Code` on a branch with the Phase 1 values (section 4.1). Expect only the 8 interface addresses to change (update in place), nothing else |
| 0.4 | Check nothing else needs `10.237.97.96/28`: no static route, prefix-list or ACL on the cores refers to it (the core running configs and `route-filtering.ios` have no entry for it today) |

### Phase 1 - peering links (4 cores + APIC), pod by pod

Core first, then the APIC, from two terminals so the gap is short. For each pod:

1. Cores (example, L12-FX-01; `Ethernet1/7.14` then `Ethernet1/8.14`):

```
interface Ethernet1/7.14
  ip address 10.5.7.1/31
interface Ethernet1/8.14
  ip address 10.5.7.7/31
```

   Addresses per switch, `Ethernet1/7.14` then `Ethernet1/8.14`: L12-FX-01 `.1` and `.7`; L12-FX-02 `.5` and `.3`;
   L13-FX-01 `.9` and `.15`; L13-FX-02 `.13` and `.11` (all `10.5.7.x/31`). Nothing else on the sub-interfaces changes
   (VLAN 14, MTU, OSPF p2p, PIM, PBR stay). Pod 1 is L12, pod 2 is L13.
2. APIC: change the 8 `interface_profiles[].interfaces[].ip` values (section 4.1) in two steps, the four pod-1 values
   first, then the four pod-2 values, each with `terraform apply`.
3. Verify (per pod): `show ip ospf neighbors vrf core` shows the leaf neighbours FULL on the new /31; the BGP sessions to
   `110.1.8.11` / `110.2.8.11` (pod 1) or `210.1.8.11` / `210.2.8.11` (pod 2) are Established and their uptime shows no
   reset; `show ip route vrf core 110.1.8.11` has the new next hop; ping `10.5.7.0` - `10.5.7.15` across each link;
   APIC L3Out `vrf-02-bgp-AS-64805` shows no new faults; spot-check a workload in `10.5.0.0/24` and the K8s VIPs
   still answer.
4. After both pods verify: `copy run start` on the four cores.
5. **Rollback:** per link, put the old values back in the same order (cores: `10.237.97.x/31`; APIC: old values in the data
   file, apply). The old addresses stay in NetBox until Phase 3.3, so nothing else needs undoing.

### Phase 2 - NetBox and documentation

| # | Action | When |
| --- | --- | --- |
| 2.1 | NetBox stage `cutover`: new objects -> `active`, old -> `deprecated` with a note | right after Phase 1 verifies |
| 2.2 | Fix the files that still carry the old values (section 4.2) | same day |
| 2.3 | After a soak (suggest 1 week): NetBox stage `release` deletes the old peering addresses and prefixes, so `10.237.97.96/28` shows as free. The script refuses to run if any new object is not `active` | after the soak |
| 2.4 | Add the use of `10.5.7.0/28` to `subnets-and-router-id-notes.md` (tech-elevate block) | with 2.2 |

## 4. Changes in files

### 4.1 `tn-tech-elevate/Network-as-Code/data/06-add-pacman.nac.yaml` (the file `main.tf` loads)

Only the 8 peering `ip:` values change (lines 977 - 1139); everything else, including the K8s `10.237.97.224/28`,
`10.237.99.72/29`, the ESG selectors and line 87 (`10.237.97.133`), stays. This command was run on a temp copy and
changes only those 8 lines (plus nothing else, because the pattern only matches the `.96` - `.111` addresses):

```bash
cd tn-tech-elevate/Network-as-Code
f=data/06-add-pacman.nac.yaml
for n in $(seq 0 7);  do sed -i '' -E "s#10\.237\.97\.$((96+n))([^0-9])#10.5.7.${n}\1#g" $f; done   # pod 1 (1101, 1102)
for n in $(seq 8 15); do sed -i '' -E "s#10\.237\.97\.$((96+n))([^0-9])#10.5.7.${n}\1#g" $f; done   # pod 2 (2101, 2102)
```

**Status: done in every configuration version** (not just `06`). The same 8 lines were identical in all 28 versions
(20 in `data/`, 8 in `data-simplified-contract-names/`, including `old-06`, `csr-l3out` and the 6x/9x test variants), and
all 28 now carry the `10.5.7.x` values, so switching between versions never reintroduces the old addresses. A
word-boundary `perl` replacement was used (`10.237.97.96-111` to `10.5.7.0-15`); the diff is exactly 28 x 8 lines in the
YAML plus 16 lines in each of the two `.ios` files, and every YAML still parses.

**Now safe to apply any version:** the cores and the APIC already carry these values, so an apply changes neither the
addresses nor BFD. Keep it that way: every version must keep `bfd: true` on the 4 `12.0.0.3/.4`, `13.0.0.3/.4` peers
while the FX switches run BFD (BFD on one end only takes BGP down). The Terraform state still shows the old addresses
until the next apply refreshes it (the plan already shows no address difference); do not edit the state by hand.

### 4.2 Other places that mention the old peering addresses

| File | What |
| --- | --- |
| `tn-tech-elevate/Network-as-Code/core-routers-bgp-to-*.ios` | **Done.** Both reference configs now use `10.5.7.x` for the interface addresses and for the BGP `neighbor` lines (these two files peer BGP to the /31s; the live cores peer loopback to loopback, so no neighbour change is needed live) |
| `netbox/import-data/ip-addresses.csv`, `prefixes.csv` (generated from `10.237.97.0.xlsx`) | Re-running `netbox_load.py` after Phase 2.3 would re-create the old peering objects. Remove those rows (or the spreadsheet rows) |
| `core/bfd-rollout/backups/pre-bfd/*.txt`, `core/backups/*` | Historical backups, leave as they are; take a fresh backup after Phase 1 |
| `subnets-and-router-id-notes.md` | Add the `10.5.7.0/28` use (2.4) |

## 5. NetBox

NetBox is not reachable from this session (no `NETBOX_URL` / `NETBOX_TOKEN`), so the script was tested on an in-memory
fake seeded with the real `import-data` rows, not on the live server. Run each stage as a dry run first.

```bash
export NETBOX_URL=https://netbox.uktme.cisco.com   # NETBOX_TOKEN in the environment, never in a file
cd cisco/uktme-lab/netbox/scripts
python3 netbox_tech_elevate_readdress.py add --cafile ../certs/<lab-ca>.pem            # dry run
python3 netbox_tech_elevate_readdress.py add --cafile ../certs/<lab-ca>.pem --apply
```

| Stage | New objects (`10.5.7.x`) | Old objects (`10.237.97.96/28`) |
| --- | --- | --- |
| `add` | created `reserved`: `10.5.7.0/24` (set to container) and `10.5.7.0/28` in `tech-elevate:vrf-01`; the 8 /31 prefixes in `core-to-tech-elevate:vrf-02`; the 16 addresses (ACI end in `tech-elevate:vrf-02`, core end in `core`) with /31 masks, `FX-02` spelled correctly, and the interface assignment copied if the old address had one; placeholder DHCP range `10.5.7.128-254` removed | untouched |
| `cutover` | `active` | `deprecated`, comment names the replacement |
| `release` | unchanged | deleted. The import data has only 4 of the 8 /31 prefixes (pod 2 was imported with /24 masks), so expect about 16 addresses and 4 prefixes. Frees `10.237.97.96/28` |
| `revert` | back to `reserved` | back to `active` |

It creates the two VRFs only if they do not exist, and only touches objects whose tenant is `tech-elevate` or empty.
Nothing in `10.237.97.224/28` or `10.237.99.72/29` is read for change or modified.

## 6. Risks

| # | Risk | Mitigation |
| --- | --- | --- |
| 1 | A link is down for up to 40 s per change (no BFD) | pod by pod; BGP is loopback to loopback with a 180 s hold |
| 2 | One side changed, the other not (typo) | two terminals, verify OSPF FULL after each pod, rollback is the same edit reversed |
| 3 | A `terraform apply` of a stale branch re-applies the old values | merge the data-file change before the window |
| 4 | NetBox re-import re-creates the old objects | update the CSV/spreadsheet rows (4.2) |
| 5 | Old `10.237.97.96/28` is reused for something else too early | only run `release` after the soak |
