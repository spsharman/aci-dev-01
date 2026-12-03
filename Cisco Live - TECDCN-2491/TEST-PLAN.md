# Test plan - TECDCN-2491 BGP peering

Companion to [CUT-SHEET.md](CUT-SHEET.md). Design: OSPF area 0 on the 8 /31 links carries the loopbacks; eBGP (AS64812 to AS64800) runs loopback to loopback with multihop 2.

Names: leaf VRF `TECDCN-2491:vrf-01`; core VRF `core`.

## Success criteria

1. All **8** OSPF adjacencies on the /31 links are `FULL`.
2. All **8** BGP sessions are `Established` (2 per core switch).
3. The cores learn `192.168.30.0/24`, `192.168.31.0/24` and `192.168.32.0/24` from AS64812; the leaves learn a default route (and the lab's other prefixes) from AS64800.
4. An endpoint in each new subnet reaches the core services and the internet.
5. Losing one link or one core switch does not break connectivity.

## Stage A - ACI side (done before any core change)

| ID | Test | Command / action | Expected |
| --- | --- | --- | --- |
| A1 | Objects exist | APIC: Tenants > TECDCN-2491 | VRF, 4 BDs, 3 EPGs in `network-segments-epgs-and-vlans`, L3Out `vrf-01-bgp-AS-64812`, extEPG `all-external-subnets`, contract `intra-vrf` on vzAny |
| A2 | Interfaces deployed | on each border leaf: `show ip interface brief vrf TECDCN-2491:vrf-01` | sub-interfaces (eth1/7.x, eth1/8.x) with the 192.168.39.x addresses and the loopback (110.1.11.11 etc.) are up |
| A3 | Router ID | `show ip ospf vrf TECDCN-2491:vrf-01` / `show bgp process vrf TECDCN-2491:vrf-01` | router ID 110.1.11.1 (1101), 110.2.11.1 (1102), 210.1.11.1 (2101), 210.2.11.1 (2102) |
| A4 | Expected faults only | `moquery -c faultInst -f 'fault.Inst.dn*"TECDCN-2491"'` | only down-type faults for OSPF/BGP/links (no config or domain faults) |
| A5 | vzAny contract | APIC: VRF vrf-01 > EPG Collection for VRF | `intra-vrf` as provider and consumer |

## Stage B - Core switches (one switch at a time)

Order: L12-FX-01, L12-FX-02, L13-FX-01, L13-FX-02. Run B1 to B4 after each switch, for the rows that involve it.

### B1. Layer 3 reachability of the /31 links

On the core:

```
show interface Ethernet1/7.17 brief
show interface Ethernet1/8.17 brief
ping 192.168.39.0 vrf core source 192.168.39.1        ! example for L12-FX-01 eth1/7.17
ping 192.168.39.0 vrf core packet-size 1472 df-bit
```

On the leaf: `ping 192.168.39.1 vrf TECDCN-2491:vrf-01`.

| Link | From | Ping target | Expected |
| --- | --- | --- | --- |
| 1 | leaf 1101 | 192.168.39.1 (L12-FX-01) | success |
| 2 | leaf 1101 | 192.168.39.3 (L12-FX-02) | success |
| 3 | leaf 1102 | 192.168.39.5 (L12-FX-02) | success |
| 4 | leaf 1102 | 192.168.39.7 (L12-FX-01) | success |
| 5 | leaf 2101 | 192.168.39.9 (L13-FX-01) | success |
| 6 | leaf 2101 | 192.168.39.11 (L13-FX-02) | success |
| 7 | leaf 2102 | 192.168.39.13 (L13-FX-02) | success |
| 8 | leaf 2102 | 192.168.39.15 (L13-FX-01) | success |

If a ping fails: cabling (`show lldp neighbors`), dot1q 17 on both sides, /31 addressing, `vrf member core`.

### B2. OSPF adjacency and loopback reachability

On the core:

```
show ip ospf neighbors vrf core | include 192.168.39
show ip route vrf core 110.1.11.11
show ip route vrf core 110.2.11.11
```

On the leaf:

```
show ip ospf neighbors vrf TECDCN-2491:vrf-01
show ip route vrf TECDCN-2491:vrf-01 12.0.0.3
show ip route vrf TECDCN-2491:vrf-01 12.0.0.4
```

Expected: each leaf has 2 neighbors in `FULL` state (one per core switch), and the leaf learns the core loopbacks (12.0.0.3 / 12.0.0.4 for pod 1, 13.0.0.3 / 13.0.0.4 for pod 2) via OSPF. Each core learns its two leaves' loopbacks.

Loopback to loopback ping (this is what BGP uses):

| From | Command | Expected |
| --- | --- | --- |
| core L12-FX-01 | `ping 110.1.11.11 vrf core source 12.0.0.3` | success |
| core L12-FX-01 | `ping 110.2.11.11 vrf core source 12.0.0.3` | success |
| core L12-FX-02 | `ping 110.1.11.11 vrf core source 12.0.0.4` and `110.2.11.11` | success |
| core L13-FX-01 | `ping 210.1.11.11 vrf core source 13.0.0.3` and `210.2.11.11` | success |
| core L13-FX-02 | `ping 210.1.11.11 vrf core source 13.0.0.4` and `210.2.11.11` | success |
| leaf 1101 | `ping 12.0.0.3 vrf TECDCN-2491:vrf-01 source 110.1.11.11` (and 12.0.0.4) | success |
| leaf 1102 | `ping 12.0.0.3 vrf TECDCN-2491:vrf-01 source 110.2.11.11` (and 12.0.0.4) | success |
| leaf 2101 | `ping 13.0.0.3 ... source 210.1.11.11` (and 13.0.0.4) | success |
| leaf 2102 | `ping 13.0.0.3 ... source 210.2.11.11` (and 13.0.0.4) | success |

### B3. BGP sessions

On each core:

```
show bgp vrf core ipv4 unicast summary | include 110\.[12]\.11|210\.[12]\.11
show bgp vrf core ipv4 unicast neighbors 110.1.11.11 | include "BGP state|remote AS|Hold|Keepalive|external"
```

On each leaf:

```
show bgp ipv4 unicast summary vrf TECDCN-2491:vrf-01
show bgp sessions vrf TECDCN-2491:vrf-01
```

| Core neighbor | Core switch | Peer | Remote AS | Expected |
| --- | --- | --- | --- | --- |
| 110.1.11.11 | L12-FX-01 | leaf 1101 | 64812 | Established |
| 110.2.11.11 | L12-FX-01 | leaf 1102 | 64812 | Established |
| 110.1.11.11 | L12-FX-02 | leaf 1101 | 64812 | Established |
| 110.2.11.11 | L12-FX-02 | leaf 1102 | 64812 | Established |
| 210.1.11.11 | L13-FX-01 | leaf 2101 | 64812 | Established |
| 210.2.11.11 | L13-FX-01 | leaf 2102 | 64812 | Established |
| 210.1.11.11 | L13-FX-02 | leaf 2101 | 64812 | Established |
| 210.2.11.11 | L13-FX-02 | leaf 2102 | 64812 | Established |

`Established` means the `State/PfxRcd` column shows a number, not `Idle`, `Active` or `Connect`. The leaf-side list is 12.0.0.3, 12.0.0.4 (pod 1) and 13.0.0.3, 13.0.0.4 (pod 2), remote AS 64800.

Troubleshooting order if a session is not up:
1. B2 loopback to loopback ping fails: OSPF problem (area 0, p2p network type, loopback advertised, `ip router ospf core area 0.0.0.0` on loopback0).
2. Ping works but BGP is `Active`/`Idle`: AS numbers (core `remote-as 64812`, ACI `remote_as 64800`, `local_as 64812`), `ebgp-multihop 2` on the core, `update-source loopback0`, ttl 2 on the ACI peer.
3. ACI faults under `Tenants > TECDCN-2491 > Networking > L3Outs > vrf-01-bgp-AS-64812`.

### B4. Prefix exchange

On the core:

```
show bgp vrf core ipv4 unicast neighbors 110.1.11.11 routes
show bgp vrf core ipv4 unicast neighbors 110.1.11.11 advertised-routes
show ip route vrf core 192.168.30.0/24
show ip route vrf core 192.168.31.0/24
show ip route vrf core 192.168.32.0/24
```

Expected: 192.168.30.0/24, 192.168.31.0/24 and 192.168.32.0/24 are received with AS path 64812 and installed in the `core` VRF. 6.6.6.0/24 (PBR) and the 192.168.39.0/28 /31 links are **not** received over BGP.

On a leaf:

```
show ip route vrf TECDCN-2491:vrf-01 bgp
show bgp ipv4 unicast vrf TECDCN-2491:vrf-01
```

Expected: a default route and the lab's other prefixes learned from AS64800, next hop = core loopback.

## Stage C - Data path

Use a VM in `192.168.30.0/24` on the `hx-dev-01-vds-01` port group for EPG `192.168.30.0_24`. Repeat for 192.168.31.0/24 and 192.168.32.0/24.

| ID | Test | Command | Expected |
| --- | --- | --- | --- |
| C1 | DHCP | endpoint requests an address | gets an address (only when the DHCP server has a scope for the subnet; the NetBox ranges are not in `dhcpd.conf` yet, so use a static address if not) |
| C2 | Gateway | `ping 192.168.30.1` | success |
| C3 | Core services | `ping 10.237.97.133`; `nslookup cisco.com 10.237.97.134` | success |
| C4 | Internet | `curl -I https://www.cisco.com` | success |
| C5 | Return path | from a core switch: `ping <endpoint> vrf core` | success |
| C6 | Between the new subnets | ping 192.168.30.x to 192.168.31.x | success (intra-vrf any-any) |
| C7 | Path | `traceroute 8.8.8.8 vrf TECDCN-2491:vrf-01` on the leaf | first hop is a core FX address in 192.168.39.0/28 |
| C8 | PBR BD only | APIC: BD `6.6.6.0_24` has no L3Out and `public: false` | 6.6.6.0/24 is not advertised |

## Stage D - Resilience (before the event)

| ID | Test | Action | Expected |
| --- | --- | --- | --- |
| D1 | One link down | `shutdown` `Ethernet1/7.17` on L12-FX-01 | OSPF adjacency drops; BGP sessions to that leaf survive via the other core switch's path where the loopback is still reachable; endpoints stay up; `no shutdown` restores it |
| D2 | Silent failure timing | block one BGP session without bringing the link down and time it | up to the hold time (180 s) until BFD is added; record the result |
| D3 | Core switch loss | isolate L12-FX-01 (window only) | L12-FX-02 sessions stay up, endpoints keep working |

## Stage E - NetBox and documentation

| ID | Test | Expected |
| --- | --- | --- |
| E1 | Re-run both NetBox scripts in dry-run | `0 to create` |
| E2 | `TECDCN-2491:vrf-01` shows the 192.168.30-32.0/24 workload prefixes and the 192.168.39.0/24 peering container (192.168.39.0/28), 8 peering /31 prefixes in `core-to-TECDCN-2491:vrf-01` and 16 addresses | yes |
| E3 | ASN 64812 (RIR `uktme lab`) assigned to tenant TECDCN-2491 | yes |
| E4 | Router IDs and loopbacks exist for all fabric nodes with no duplicates | yes |
| E5 | Notes file and NAT route-map doc updated | open (see CUT-SHEET step 6) |

## Evidence to keep

Output of B2 and B3 for the four cores and the leaf sessions, plus C3 and C4. Attach to the change record.

## Pass / fail

The change passes when A, B and C are green. D is informational. If a B3 session does not establish, stop, fix it, and do not move to the next core switch until it does.
