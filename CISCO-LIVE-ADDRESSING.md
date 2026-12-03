# Cisco Live addressing scheme

One number per tenant, the **decade** `D` (10, 20, 30). It is the number that shows on the slides, and everything else follows from it.
`192.168.x.x` is Cisco Live only, so a `192.168` peering address tells you the link is for a CL presentation.

In scope: the four tenants used in presentations (BRKDCN-2984, BRKDCN-2959, BRKDCN-2959-DMZ, TECDCN-2491). tech-elevate is **out of scope**.

| What | Rule |
| --- | --- |
| Workload subnets | `192.168.D.0/24`, `192.168.(D+1).0/24`, `192.168.(D+2).0/24` |
| L3Out peering (links to the cores) | **the end of the decade**: one `/28` at `192.168.(D+9).0/28`, inside `192.168.(D+9).0/24`. 8 x /31 links, leaf end even, core end odd, link n at offset `2(n-1)` |
| DMZ (`BRKDCN-2959-DMZ`) | stays in `172.16` space on purpose: workloads `172.16.10-12.0/24`, peering `172.16.19.0/28` (shared floating-SVI segment, not /31s) |

The decade therefore reads: `D`, `D+1`, `D+2` are the workloads, `D+3` to `D+8` are spare, `D+9` is the peering.

## Tenants

Each cut sheet is in the tenant's folder (`ADDRESSING-CUT-SHEET.md`).

| Tenant | Decade | Workload /24s | L3Out peering /28 | Today | Frees | Cut sheet |
| --- | --- | --- | --- | --- | --- | --- |
| BRKDCN-2984 | 10 | `192.168.10-12.0` (already) | `192.168.19.0/28` (**done 1 Nov 2026**; new L3Out with BFD, BGP up) | was `10.237.97.56-71`, cores only, BGP Idle | `10.237.97.56/29`, `.64/29` (NetBox cut over; released after the soak) | [BRKDCN-2984](Cisco%20Live%20-%20BRKDCN-2984/ADDRESSING-CUT-SHEET.md) |
| BRKDCN-2959 | 20 | `192.168.20-22.0` (**done 1 Nov 2026**) | `192.168.29.0/28` (**done 1 Nov 2026**, BFD on) | was `10.237.97.40-55` | `10.237.97.40/29`, `.48/29` (released in NetBox after the soak) | [BRKDCN-2959](Cisco%20Live%20-%20BRKDCN-2959/ADDRESSING-CUT-SHEET.md) |
| BRKDCN-2959-DMZ | 10 (172.16) | `172.16.10-12.0` (already) | `172.16.19.0/28` | `10.237.99.80/28` (floating SVI) | `10.237.99.80/28` | [BRKDCN-2959-DMZ](Cisco%20Live%20-%20BRKDCN-2959-DMZ/ADDRESSING-CUT-SHEET.md) (**plan only**) |
| TECDCN-2491 | 30 | `192.168.30-32.0` (**done 1 Nov 2026**) | `192.168.39.0/28` (**done 1 Nov 2026**, BFD on) | was `10.5.47.0/28` and `10.5.40-42` | `10.5.47.0/28` and the `10.5.40.0/21` (NetBox cut over; released after the soak) | [TECDCN-2491](Cisco%20Live%20-%20TECDCN-2491/ADDRESSING-CUT-SHEET.md) |

Peering /28 layout (`/31` link n: leaf `base + 2(n-1)`, core `leaf + 1`):

| Tenant | links 1 to 8 (leaf / core) |
| --- | --- |
| BRKDCN-2984 `192.168.19.0/28` | .0/.1  .2/.3  .4/.5  .6/.7  .8/.9  .10/.11  .12/.13  .14/.15 |
| BRKDCN-2959 `192.168.29.0/28` | .0/.1  .2/.3  .4/.5  .6/.7  .8/.9  .10/.11  .12/.13  .14/.15 |
| TECDCN-2491 `192.168.39.0/28` | .0/.1  .2/.3  .4/.5  .6/.7  .8/.9  .10/.11  .12/.13  .14/.15 |

The cabling is the same for every tenant, so link n is always the same leaf port and core port (see any cut sheet, section 2.2).

## Overlaps to resolve (found 1 Nov 2026)

Other tenants in the repos already use `192.168.x` ranges that overlap the decades above. They do not block the peering work, except where noted.

| Range | Used by | Action |
| --- | --- | --- |
| `192.168.10-15` | `tn-rwhitear` (was public, shared subnets) | **moved in the files on 1 Nov 2026 to `10.5.96.0/21`** (`10.5.96-101.0/24`; no L3Out or BGP of its own, the prefixes are leaked to `shared-services:vrf-01` and advertised by its L3Out). The tenant is not deployed (empty Terraform state), so nothing overlaps on the fabric; the plan is 113 to add, nothing applied. NetBox VRF `rwhitear:vrf-01` and the `/21` are registered |
| `192.168.19.0/24` (also `16-18`) | `tn-containers` (L3Out route-match prefix) | checked 1 Nov: that tenant is only a template file, nothing deployed in the APIC or the cores, so the BRKDCN-2984 peering block does not conflict. Move it before ever deploying it |
| `192.168.20-25` | `tn-roxadiaz` | **to be deleted** (decided); until then it overlaps the CL decade 20 |
| `192.168.30-35` | `tn-ndsouzar` | **to be deleted** (decided); until then it overlaps the CL decade 30 |
| `172.16.13.0/24` | BRKDCN-2959 NAT L3Out (versions 18-20) | why the DMZ peering is at `172.16.19`, not `172.16.13` |

`subnets-and-router-id-notes.md` records only the CL ranges and now lists the decades of this scheme (BRKDCN-2984 on 10-12, BRKDCN-2959 on 20-22). Update the other tenants when their peering is done.

## Keep out

| Range | Why |
| --- | --- |
| decade 0 (`192.168.0-9`) | dCloud/vPod: `192.168.1.0/24`, `.2`, `.3`, `.8` are in the core filters |
| decade 80 (`192.168.80-89`) | `192.168.81.0/24` is in the core filters |
| decade 150 (`192.168.150-159`) | the BRKDCN-2984 files use `192.168.150-156`; renumber those or skip the decade |

## Core policy

The NAT redirect and exemption ACLs on the cores match `10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16` as whole ranges and exempt corporate and the
core loopbacks, so any peering address in `192.168.x.x` or `172.16.x.x` needs no core ACL change, and nothing is lost by not summarising per tenant. The BGP/BFD
control plane runs between loopbacks, which are exempt.

## Not done yet (separate from the peering work)

- DHCP scopes for the new ranges are **done on the ISC server (1 Nov 2026)**: second half of each subnet (`.128-.254`), `/32` clients, option 121/249 routes via the gateway, for `192.168.10-13`, `192.168.20-22`, `192.168.30-32`, `172.16.10-12` and the `10.5.x` tenants (scopes live in `uktme-lab/dhcp/dhcpd.conf`). They still have to be recreated on the dnsmasq server when that move happens. The 2959 tenant's `tn-shared-services` external EPG `BRKDCN-2959-subnets` already uses the new prefixes in the applied configuration.
- BRKDCN-2984: the `netbox/import-data` CSV rows and the NetBox `release`; versions 10 and 11 cannot apply 9 EPG contract relations (EPGs selected by ESGs cannot hold contracts), see the 2984 cut sheet section 6.3.
- TECDCN-2491: NetBox `release` of `10.5.47.0/28` and `10.5.40.0/21` after the soak (decide first with `tn-demo-01`, which the 14 Oct plan gave the same block).
- `tn-rwhitear`: review and apply the new `10.5.96.0/21` configuration when wanted (plan: 113 to add) (its DHCP scopes `10.5.96-101` already exist on the ISC server). Delete `tn-roxadiaz` and `tn-ndsouzar`.
- BRKDCN-2984 files that use `192.168.150-156`.

## Tools

`core/bfd-rollout/te_readdress.py --tenant <T>` (core + APIC per link), `core/bfd-rollout/fx_aci_bfd.py --tenant <T>` (`step` / `unbind`, BFD),
`netbox/scripts/netbox_tech_elevate_readdress.py --tenant <T>` (NetBox; the name is historical, it serves every tenant). All dry-run by default.
