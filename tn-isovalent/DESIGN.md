# Isovalent ACI Tenant Network Design

## Overview

The Isovalent ACI tenant (`tn-isovalent`) is configured for the UK TME lab to provide network services for Kubernetes workloads, container networking, and lab infrastructure. The design uses a multi-VRF architecture to segregate traffic and enable flexible routing policies.

**Tenant Subnet Allocations:**
- Corporate/Management: `10.237.101.0/26` (64 addresses)
- Pod/Workload: `10.237.101.128/27` (32 addresses)
- Internal: `10.100.7.0/24`, `10.100.8.0/24`, `10.100.9.0/24`

## VRF Architecture

The tenant uses three Virtual Routing and Forwarding (VRF) contexts to segregate different traffic types and enable independent routing policies:

```
                        ┌─────────────────┐
                        │   External      │
                        │   Networks      │
                        │  (Core/Labs)    │
                        └────────┬────────┘
                                 │
                        ┌────────▼────────┐
                        │    vrf-01       │
                        │  (core-vrf)     │
                        │  Route Summaries│
                        │   & Leaks       │
                        └────┬───────┬────┘
                             │       │
         ┌───────────────────┘       └──────────────────┐
         │                                              │
    ┌────▼──────────────┐                    ┌──────────▼─────┐
    │    vrf-02         │                    │     vrf-03     │
    │  (default-vrf)    │                    │                │
    │  Workload/BGP     │                    │  Secondary     │
    │   Cilium L3       │                    │  Segments      │
    │                   │                    │                │
    └────────────────────┘                    └────────────────┘
         │                                             │
    ┌────┴─────────────────┐              ┌───────────┴──────┐
    │ Bridge Domains:      │              │ Bridge Domains:  │
    │ • 10.237.101.96/28   │              │ • 10.100.7.0/24  │
    │ • 10.237.101.144/28  │              │ • 10.100.8.0/24  │
    │ • 6.6.6.0/24 (PBR)   │              │ • 10.100.9.0/24  │
    └──────────────────────┘              │ • 6.6.6.0/24(PBR)│
                                           └──────────────────┘
```

### vrf-01 (core-vrf)

**Purpose:** Transit and aggregation VRF for connectivity to core lab networks

**Key Characteristics:**
- Route summarization for external advertisement
- Leak point for default route distribution to workload VRFs
- Connects to external lab infrastructure

**Route Summarization (Advertised via BGP):**
- `10.100.0.0/16` - Aggregated internal prefix
- `10.237.101.0/25` - Corporate subnet summary
- `10.237.101.128/27` - Pod subnet summary

**External Route Leaks (Incoming):**
- `0.0.0.0/0` (default route) → leaked to vrf-02 and vrf-03

### vrf-02 (default-vrf)

**Purpose:** Primary workload and container networking VRF

**Key Characteristics:**
- BGP-enabled with Cilium CNI integration
- Cilium uses this VRF for pod-to-pod routing
- Dynamic routing via BGP with aggressive timers (1s keepalive, 3s hold)
- Container workloads and Kubernetes pods
- DHCP services for IP allocation

**BGP Configuration:**
- Address Family Context: Cilium CNI optimized
  - eBGP ECMP: 64 paths
  - iBGP ECMP: 64 paths
  - Local ECMP: 4 paths
- Timers (Cilium CNI):
  - Keepalive: 1 second (aggressive for rapid convergence)
  - Hold: 3 seconds
  - Stale: 6 seconds
  - Max AS limit: 1
- Best Path Policy: AS-path multipath relax enabled

**Security Contracts:**
- Permits traffic to external subnets
- Permits from core services
- Permits to core services
- Permits to lab desktops

**Internal Subnet Leaks:**
- `10.237.101.96/28` → vrf-01 (core interconnect)
- `10.237.101.144/28` → vrf-01 and vrf-03 (inter-VRF communication)

## Bridge-Domain Organization

Bridge-domains provide the switching and VLAN contexts for subnets within each VRF.

### vrf-02 Bridge-Domains

#### 1. 10.237.101.96_28 (Corporate Subnet)
```
Alias:         vrf-02-corporate-subnet
Subnet:        10.237.101.97/28
Gateway:       10.237.101.97
Scope:         Public, Shared
DHCP:          dhcp.uktme.cisco.com
Traffic Mode:  Proxy (unknown unicast)
Endpoints:     VMware VMM Domain (hx-dev-01-vds-01)
EPG Name:      10.237.101.96_28
Shared:        true (accessible from other VRFs)
ND/RA Prefix:  Disabled
```

**Use Case:** Corporate/management network for lab infrastructure access

#### 2. 10.237.101.144_28 (Corporate Subnet - Secondary)
```
Alias:         vrf-02-corporate-subnet
Subnet:        10.237.101.145/28
Gateway:       10.237.101.145
Scope:         Public, Shared
DHCP:          dhcp.uktme.cisco.com
Traffic Mode:  Proxy (unknown unicast)
Shared:        true (accessible from vrf-03)
ND/RA Prefix:  Disabled
```

**Use Case:** Secondary corporate network segment for redundancy/expansion

#### 3. 6.6.6.0_24-vrf-02 (PBR Internal)
```
Alias:         vrf-02-internal-subnet
Subnet:        6.6.6.1/24
Gateway:       6.6.6.1
Scope:         Internal (not advertised)
Traffic Mode:  Proxy (unknown unicast)
Shared:        false
```

**Use Case:** Internal Policy-Based Routing (PBR) subnet for traffic steering; not advertised externally

#### 4. 10.100.13.0_24 (Bare-Metal Nodes via VLAN Subinterface) — NEW
```
Alias:         vrf-02-bm-nodes-subnet-new
Subnet:        10.100.13.1/24
Gateway:       10.100.13.1
Scope:         Public (not shared)
DHCP:          dhcp.uktme.cisco.com
Traffic Mode:  Proxy (unknown unicast)
Endpoints:     Physical Domain (isovalent-nodes)
EPG Name:      10.100.13.0_24
VLAN:          54 (tagged access on vpc_to_smart-switch)
Shared:        false (internal segment)
ND/RA Prefix:  Disabled
```

**Use Case:** New dedicated subnet for bare-metal Kubernetes nodes using VLAN 54 (tagged subinterface on Linux). Nodes can reach external lab networks and core services. ESG provides contract-based access control.

**Integration Notes:**
- Nodes connect via physical domain "isovalent-nodes" on vpc_to_smart-switch port-channel
- VLAN 54 is configured on the ACI leaf nodes (1101/1102) and ToR switch ports
- Nodes need Linux VLAN interface: `ip link add link eth0 name eth0.54 type vlan id 54`
- Configure IP within 10.100.13.0/24 range (gateway: 10.100.13.1)
- Static port bindings: vpc_to_smart-switch, VLAN 54 on nodes 1101/1102 (nodes 2101/2102 may be added later)

### vrf-03 Bridge-Domains

#### 1. 10.100.7.0_24 (Internal Segment)
```
Alias:         vrf-03-internal-subnet
Subnet:        10.100.7.1/24
Gateway:       10.100.7.1
Scope:         Public, Shared
DHCP:          dhcp.uktme.cisco.com
Traffic Mode:  Proxy (unknown unicast)
ND/RA Prefix:  Disabled
```

**Use Case:** Internal services or secondary segment for distributed workloads

#### 2. 10.100.8.0_24 (Internal Segment)
```
Alias:         vrf-03-internal-subnet
Subnet:        10.100.8.1/24
Gateway:       10.100.8.1
Scope:         Public, Shared
DHCP:          dhcp.uktme.cisco.com
Traffic Mode:  Proxy (unknown unicast)
ND/RA Prefix:  Disabled
```

**Use Case:** Internal services or secondary segment for distributed workloads

#### 3. 10.100.9.0_24 (Reserved/Unused)
```
Alias:         vrf-03-internal-subnet
Scope:         Internal
Traffic Mode:  Flood (not proxy)
Unicast Routing: Disabled
Subnets:       None active
```

**Use Case:** Reserved for future use; not currently active

#### 4. 6.6.6.0_24-vrf-03 (PBR Internal)
```
Alias:         vrf-03-internal-subnet
Subnet:        6.6.6.1/24
Gateway:       6.6.6.1
Scope:         Internal (not advertised)
Traffic Mode:  Proxy (unknown unicast)
Shared:        false
```

**Use Case:** Internal Policy-Based Routing (PBR) subnet for traffic steering; not advertised externally

## Network Addressing Summary

### IP Address Allocation

| Subnet | VRF | Type | Usable Hosts | Purpose |
|--------|-----|------|--------------|---------|
| 10.237.101.96/28 | vrf-02 | Public | 14 | Corporate/Management |
| 10.237.101.144/28 | vrf-02 | Public | 14 | Corporate/Management (Secondary) |
| 10.100.13.0/24 | vrf-02 | Public | 254 | Bare-Metal Nodes (NEW) |
| 10.100.7.0/24 | vrf-03 | Public | 254 | Internal Services |
| 10.100.8.0/24 | vrf-03 | Public | 254 | Internal Services |
| 10.100.9.0/24 | vrf-03 | Reserved | - | Reserved/Future |
| 6.6.6.0/24 | vrf-02/vrf-03 | PBR Internal | 254 | Policy-Based Routing |

**Tenant Allocations:**
- Total Corporate: 28 addresses (10.237.101.96/28 + 10.237.101.144/28)
- Bare-Metal Nodes: 254 addresses (10.100.13.0/24) — NEW
- Total Internal (vrf-03): 508 addresses (10.100.7.0/24 + 10.100.8.0/24)
- PBR Steering: 254 addresses per VRF (not advertised)

## Connectivity and Routing

### Inter-VRF Connectivity

**vrf-02 ↔ vrf-03:**
- Leaked subnet: `10.237.101.144/28` from vrf-02 to vrf-03
- Allows selected resources in vrf-03 to reach corporate management networks

**vrf-02 ↔ vrf-01:**
- Leaked subnets:
  - `10.237.101.96/28` (corporate network primary)
  - `10.237.101.144/28` (corporate network secondary)
- Provides connectivity to core lab infrastructure
- Routes are advertised via BGP to external systems

**vrf-03 ↔ vrf-01:**
- Default route leak: `0.0.0.0/0` from vrf-01
- Allows vrf-03 workloads to reach external networks via core

### BGP Integration

**vrf-02 BGP Details:**
- Dynamic routing for Cilium CNI integration
- Aggressive convergence timers for fast pod-to-pod failover
- Multi-path load balancing (up to 64 paths eBGP, 64 iBGP)
- AS-path multipath relaxation for ECMP

**Route Advertisements (from vrf-01):**
- Summary routes protect internal subnet details
- Aggregated prefixes: 10.100.0.0/16, 10.237.101.0/25, 10.237.101.128/27
- External systems see only aggregates, not individual subnets

### DHCP Services

All public bridge-domains are configured with DHCP relay pointing to `dhcp.uktme.cisco.com`:
- vrf-02: 10.237.101.96/28, 10.237.101.144/28
- vrf-03: 10.100.7.0/24, 10.100.8.0/24

This enables dynamic IP allocation for lab VMs and container hosts.

## Security and Policy

### Contract-Based Access Control

**vrf-02 Contracts:**
1. **permit-to-all-external-subnets** - Outbound to lab networks
2. **permit-from-core-services** - Inbound from core infrastructure
3. **permit-to-core-services** - Outbound to core services
4. **permit-to-lab-desktops** - Communication with lab desktop environments

### BGP Security Policies

**Prefix Policies (validation):**
- Cilium CNI: Reject if prefix count > 500 (threshold: 75%)
- Smart Switch: Reject if prefix count > 100 (threshold: 75%)
- NX-OS: Reject if prefix count > 100 (threshold: 75%)

**Timer Policies:**
- **Cilium CNI**: 1s keepalive, 3s hold - rapid pod convergence
- **Core BGP**: 60s keepalive, 180s hold - stable core links
- Both enable graceful restart helper

## Design Principles

1. **Multi-VRF Segregation:** Separate VRFs for core transit (vrf-01), workload (vrf-02), and secondary services (vrf-03)

2. **BGP-Driven Container Networking:** vrf-02 enables Cilium to announce pod routes dynamically with aggressive timers for fast convergence

3. **Hierarchical Route Aggregation:** External advertisements use summarized routes to reduce BGP table size

4. **Shared Services:** Selected subnets are marked "public: true" and "shared: true" to enable controlled inter-VRF communication

5. **Internal PBR:** 6.6.6.0/24 PBR subnets in both vrf-02 and vrf-03 for traffic steering without external advertisement

6. **DHCP Delegation:** Centralized DHCP service simplifies IP management across corporate and internal segments

## Configuration Files

- **configuration.nac.yaml** - NAC YAML tenant configuration (single source of truth)
- **main.tf** - Terraform module declaration
- **variables.tf** - Terraform variables for APIC credentials and state management
- **backend.tf** - Terraform backend configuration (AWS S3)

See [README.md](./README.md) for deployment instructions.
