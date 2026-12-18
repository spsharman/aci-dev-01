# ACI Isovalent Tenant Configuration - Agent Context

## Overview
This document captures key learnings from configuring the Isovalent tenant (tn-isovalent) in the ACI fabric for the UKTME lab environment.

## Repository Structure

**Location**: `refs/aci-dev-01/tn-isovalent/`

**Key Files**:
- `configuration.nac.yaml` - Main NAC (Network-as-Code) configuration for all ACI objects
- `README.md` - Documentation including network testing instructions
- `Makefile` - Build/test targets
- `DESIGN.md` - Architecture and topology documentation
- `tests/network/` - Pytest-based network connectivity validation suite (21 tests)

## ACI Configuration Patterns

### 1. Bridge Domains (BD) and Subnets

**Structure**:
```yaml
bridge_domains:
  - name: 10.100.13.0_24
    description: Bare-metal nodes subnet (via Linux subinterface)
    vrf: vrf-02
    subnets:
      - ip: 10.100.13.1/24
        public: true  # Critical: enables route leaking to other VRFs
        shared: false
        nd_ra_prefix: false
```

**Key Points**:
- Subnet `public: true` is **required** for the prefix to be leaked between VRFs
- Each BD is associated with a single VRF
- The subnet IP becomes the anycast gateway for the VLAN/EPG

### 2. Endpoint Groups (EPG) and Static Ports

**Structure**:
```yaml
endpoint_groups:
  - name: '10.100.13.0_24'
    bridge_domain: '10.100.13.0_24'
    physical_domains:
      - isovalent-nodes
    static_ports:
      - channel: vpc_to_c220m5-WZP220811XJ
        pod_id: 1
        node_id: 1101
        node2_id: 1102
        vlan: 54
        deployment_immediacy: immediate
```

**Key Points**:
- EPG binds a physical/virtual domain with a bridge domain and VLAN
- **Static ports are required** for bare-metal nodes; they map specific VPC port-channels to the EPG
- Must specify **both** `channel` (port-channel name) **and** `node_id`/`node2_id` (leaf node IDs)
- `node_id` and `node2_id` come from the leaf interface profiles in access-policies
- VPC port-channels use format: `vpc_to_c220m5-<SERIAL>` (8 total in production)
- `deployment_immediacy: immediate` pushes config immediately (vs. lazy)

### 3. VRF Route Leaking

**Two Categories**:

#### a. Leaked Internal Subnets (Bridge Domain Subnets)
```yaml
vrfs:
  - name: vrf-02
    leaked_internal_subnets:
      - prefix: 10.100.13.0/24
        public: true
        destinations:
          - tenant: isovalent
            vrf: vrf-01
```

**Used for**: Subnets defined in BDs within the VRF. The prefix is from the BD, not an external route.

#### b. Leaked External Prefixes
```yaml
vrfs:
  - name: vrf-02
    leaked_external_prefixes:
      - prefix: 10.100.0.0/23
        destinations:
          - tenant: isovalent
            vrf: vrf-01
```

**Used for**: External routes learned via BGP (e.g., from L3Outs). Do not use for BD subnets.

**Critical Distinction**: 
- Internal subnets = bridge domain subnets in the source VRF
- External prefixes = routes learned from external peers (L3Outs)
- Placing a BD subnet in `leaked_external_prefixes` will not work

### 4. Physical Domains

The `isovalent-nodes` physical domain must be associated with:
- The leaf interface profiles that contain the bare-metal node VPC port-channels
- The AEPs (Attachable Entity Profiles) used by those port-channel policy groups
- The VLAN pool containing the VLANs used by bare-metal node EPGs

## Bare-Metal Node VPCs

**Pod 1 (Leaves 1101/1102)**:
- vpc_to_c220m5-WZP220811XJ
- vpc_to_c220m5-WZP220811XT
- vpc_to_c220m5-WZP220811YV
- vpc_to_c220m5-WZP220811X8
- vpc_to_c220m5-WZP220811YQ

**Pod 2 (Leaves 2103/2104)**:
- vpc_to_c220m5-WZP22031ETX
- vpc_to_c220m5-WZP22031ETL
- vpc_to_c220m5-WZP22031EUJ

**Location**: Defined in `../access-policies/data/5_leaf-interface-profiles.nac.yaml`

## Validation

### APIC Checks
1. Navigate to `Tenants` → `isovalent` → `Networking` → `Bridge Domains`
2. Click the BD (e.g., `10.100.13.0_24`)
3. Verify:
   - Subnet is listed and marked with gateway icon
   - EPGs are bound to the BD
   - No configuration faults (red alarm icons)

### Network Connectivity Testing

**Manual Test (on bare-metal node)**:
```bash
# Create VLAN interface
sudo ip link add link bond0 name bond0.54 type vlan id 54
sudo ip link set bond0.54 up
sudo ip addr add 10.100.13.100/24 dev bond0.54

# Test gateway connectivity
ping -c 5 10.100.13.1
```

**Automated Tests**:
```bash
cd refs/aci-dev-01/tn-isovalent
make network-test  # Runs 21 pytest tests
```

**Note**: pytest via brew: `/opt/homebrew/bin/pytest` (system python3 from CommandLineTools doesn't have pytest module)

### Route Leaking Validation
1. In APIC, navigate to `Tenants` → `isovalent` → `Networking` → `VRFs` → `vrf-01`
2. Look for the leaked prefix in the VRF's routing table
3. Verify it's advertised via BGP to external peers (check L3Out BGP route summary)

## Common Issues

| Issue | Cause | Fix |
|-------|-------|-----|
| EPG shows fault: "Invalid Path Configuration" | EPG static_port references wrong port-channel (e.g., smart-switch) | Ensure static_ports use correct bare-metal node VPCs and have node_id/node2_id |
| VRF validation error: "IP address duplicated between owners" | Subnet already exists on a different interface (L3Out) in same VRF | Don't place BD subnets on L3Out interfaces; use separate VLAN/IP |
| Prefix not visible in VRF-01 | BD subnet not marked `public: true` -OR- not in `leaked_internal_subnets` | Mark subnet public; add to leaked_internal_subnets with destination vrf-01 |
| Terraform plan fails: "sp.node_id is null" | static_ports missing node_id/node2_id | Add node_id/node2_id to match the VPC's leaf node assignment |

## Configuration Workflow

1. **Define Bridge Domain** in `bridge_domains` section
   - Set `vrf` to target VRF (e.g., vrf-02)
   - Define subnet with `public: true`

2. **Create EPG** in `endpoint_groups` section
   - Reference the BD
   - Assign physical_domain(s)
   - Add static_ports for each bare-metal node VPC

3. **Enable Route Leaking** in target VRF (vrf-02) → `leaked_internal_subnets`
   - Add entry for the BD subnet prefix
   - Set `public: true`
   - Destination: target VRF (e.g., vrf-01)

4. **Validate** with APIC checks and network tests

5. **Document** changes in DESIGN.md

## References

- **Access Policies**: `../access-policies/` - Leaf interface profiles, AEPs, VLAN pools
- **VRF Details**: `configuration.nac.yaml` lines 888-1050
- **BD/EPG Definitions**: `configuration.nac.yaml` lines 2050-2350
- **Route Leaking Docs**: Search for `leaked_internal_subnets` and `leaked_external_prefixes`
