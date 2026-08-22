# ☁️ Azure **Private DNS Resolver Outbound Endpoint** Terraform Module

> Provisions the egress path by which Azure clients reach an external DNS server through a forwarding ruleset. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Scope](https://img.shields.io/badge/1%20resource%20%2F%206%20inputs-2E7D32)](#)
[![Posture](https://img.shields.io/badge/plan--only-004578)](#)

---

## 🧩 Overview

- 📤 Creates **one `azurerm_private_dns_resolver_outbound_endpoint`** on a Private DNS Resolver you already own.
- 🎯 Takes a **flat `subnet_id`** — no block, no IP address, no allocation method. It is an egress path, not a listener.
- 🔴 States the constraint that catches people at `terraform destroy`: **an outbound endpoint cannot be deleted until its ruleset and that ruleset's virtual-network links are gone.**
- 🧭 Derives the **resource group and subscription** from the parent resolver's ID, because this resource has no `resource_group_name` argument of its own.
- ⚠️ States plainly that **`tags` is the only field that updates in place**.

> 💡 **Why it matters:** the outbound endpoint is the least visible resource in a hybrid-DNS setup and the one with the sharpest ordering constraint. It has no address to read, produces nothing anything outside Terraform consumes, and refuses to be deleted while a ruleset points at it — so the moment it becomes awkward is a `destroy` in a configuration where the ruleset lives somewhere else.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it genuinely helps.
- 💼 **Connect on LinkedIn:** [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  RG["terraform-azurerm-resource-group"]
  VNET["terraform-azurerm-virtual-network"]
  RESOLVER["terraform-azurerm-private-dns-resolver"]
  INB["terraform-azurerm-private-dns-resolver-inbound-endpoint"]
  OUTB["terraform-azurerm-private-dns-resolver-outbound-endpoint"]
  RS["terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset"]
  RULE["terraform-azurerm-private-dns-resolver-forwarding-rule"]
  VNL["terraform-azurerm-private-dns-resolver-virtual-network-link"]
  ONPREM["an on-premises DNS forwarder"]

  RG -->|"name feeds resource_group_name"| RESOLVER
  VNET -->|"id feeds virtual_network_id"| RESOLVER
  RESOLVER -->|"id feeds private_dns_resolver_id"| INB
  RESOLVER -->|"id feeds private_dns_resolver_id"| OUTB
  VNET -->|"a DEDICATED subnet each, never shared"| INB
  VNET -->|"a DEDICATED subnet each, never shared"| OUTB
  OUTB -->|"id feeds the ruleset endpoint list, at most 2"| RS
  RS -->|"id feeds dns_forwarding_ruleset_id"| RULE
  RS -->|"id feeds dns_forwarding_ruleset_id"| VNL
  VNL -.->|"required before any rule applies"| RULE
  INB -.->|"its private IP is what on-prem points at"| ONPREM

  classDef batch fill:#0078D4,stroke:#004578,color:#ffffff
  classDef anchor fill:#004578,stroke:#002d4d,color:#ffffff
  classDef ext fill:#f0f3f7,stroke:#9aa7b5,color:#1b2733
  class INB,OUTB,RS batch
  class RESOLVER anchor
  class RG,VNET,RULE,VNL,ONPREM ext
```

The resolver owns the service; this module owns one endpoint inside it; a forwarding ruleset consumes this module's `id`. The endpoint's subnet must be **dedicated** — Azure forbids two DNS resolver endpoints sharing one.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  NAME["name<br/>force new, provider checks non-empty only"]
  RESOLVER["private_dns_resolver_id<br/>force new, anchored so a CHILD id is rejected<br/>the docs mis-name this the endpoint id"]
  SUBNET["subnet_id<br/>FLAT, no block at all<br/>the structural difference from the inbound sibling"]
  LOC["location<br/>force new, must match the resolver region"]
  T["azurerm_private_dns_resolver_outbound_endpoint.this"]
  OUT["id, a valid RBAC scope<br/>and the value a forwarding ruleset consumes"]
  NOIP["this_endpoint_has_no_ip_address_of_its_own<br/>an egress path, not a listener"]
  SHAPE["the_inbound_and_outbound_endpoints_do_not_share_a_shape"]
  ORDER["this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links<br/>destroy order, not create order"]
  INHERIT["resource_group_name, subscription_id<br/>DERIVED from the resolver id, not configurable"]
  CHURN["tags_are_the_only_field_that_updates_in_place<br/>recreating_this_endpoint_interrupts_conditional_forwarding_out_of_azure"]

  NAME --> T
  RESOLVER --> T
  SUBNET --> T
  LOC --> T
  T --> OUT
  T --> NOIP
  SUBNET --> SHAPE
  OUT --> ORDER
  RESOLVER --> INHERIT
  SUBNET --> CHURN

  classDef keystone fill:#004578,stroke:#002d4d,color:#ffffff
  classDef io fill:#0078D4,stroke:#004578,color:#ffffff
  classDef note fill:#f0f3f7,stroke:#9aa7b5,color:#1b2733
  class T keystone
  class NAME,RESOLVER,SUBNET,LOC,OUT io
  class NOIP,SHAPE,ORDER,INHERIT,CHURN note
```

| Resource | Count | Notes |
|---|---|---|
| `azurerm_private_dns_resolver_outbound_endpoint.this` | 1 | The keystone |
| `timeouts` block | 0..1 | All four operations; **`delete` is the one worth raising** |

---

## ✅ Provider / Versions

| Item | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None here** — the caller configures `provider "azurerm" { features {} }`, auth and subscription |
| ARM type | `Microsoft.Network/dnsResolvers/outboundEndpoints` |

**Schema notes that bite**

- 🔴 **`subnet_id` is FLAT here and nested on the inbound sibling.** That module takes `ip_configurations = [{ subnet_id = ... }]` — a required block with a maximum of one entry, plus an address and an allocation method. This one takes the subnet directly. The two resources are named as a pair and are not interchangeable.
- 🔴 **`tags` is the only field the provider's update path touches.** `name`, `private_dns_resolver_id`, `subnet_id` and `location` are all force-new.
- 🔴 **There is no `resource_group_name` argument.** The endpoint inherits the resolver's. The sibling **ruleset** module *does* take one.
- 🔴 **Deletion is ordered.** Microsoft: an outbound endpoint cannot be deleted until the forwarding ruleset attached to it — and every virtual-network link beneath that ruleset — has been deleted first.
- ⚠️ **The published documentation mis-describes `private_dns_resolver_id`** as "the ID of the Private DNS Resolver Outbound Endpoint". It is the ID of the **resolver**. The same copy-paste error appears on the inbound endpoint's page.
- ⚠️ **`name`'s only provider check is non-empty.** Azure publishes no name pattern, so this module invents no character set.
- ⚠️ **`location` is required and force-new**, and must match the parent resolver's region — which a resolver's Resource ID does not carry.

---

## 🔑 Required Azure RBAC Roles / Permissions

| Principal | Permission | Scope | Why |
|---|---|---|---|
| The Terraform identity | **`Private DNS Zone Contributor`**, or `Network Contributor` | The resolver, or its resource group | Managing resolver endpoints |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/write` | The resolver | Create, and **every replacement** — which is every change but a tag change |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/read` | The resolver | Refresh and plan |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/delete` | The resolver | Destroy — **and it fails while a ruleset is attached, whatever role you hold** |
| The Terraform identity | `Microsoft.Network/virtualNetworks/subnets/join/action` | The **subnet** | Attaching the endpoint to the subnet. A permission on the resolver alone is not enough |

✅ **Plan access is NOT credential access.** Nothing in this module is sensitive.

🔴 **The security question here is egress.** An outbound endpoint is the path by which DNS queries leave Azure for a server someone else controls. What is *forwarded* is decided by the rules inside the ruleset, not here — but this endpoint is what makes any of it reachable.

---

## Azure Prerequisites

- **`Microsoft.Network` registered** on the subscription.
- **An existing Private DNS Resolver**, referenced by Resource ID.
- 🔴 **A dedicated subnet, delegated to `Microsoft.Network/dnsResolvers`**, used for nothing else, **/28 to /24**, and **inside the virtual network the parent resolver references**. Not derivable from a Resource ID, so not checked here.
- 🔴 **A different subnet from the inbound endpoint's** — two DNS resolver endpoints cannot share one.
- ⚠️ **No IPv6-enabled subnet.**
- **Room within the published limits**: five outbound endpoints per resolver, and at most two rulesets referencing any one endpoint.
- 🔴 **A destroy plan that removes the ruleset first**, which comes for free only if the ruleset is in the same configuration.

---

## 📁 Module Structure

```text
terraform-azurerm-private-dns-resolver-outbound-endpoint/
├── providers.tf     # required_version + pinned azurerm; no provider block
├── variables.tf     # 6 inputs, 9 validation blocks
├── main.tf          # one keystone `this`, derived locals
├── outputs.tf       # 22 outputs; id first
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = module.dns_resolver.id
  location                = module.dns_resolver.location
  subnet_id               = module.hub_vnet.subnet_ids["snet-dns-outbound"]
}
```

> ℹ️ The caller configures the provider, its authentication, and the mandatory `features {}` block. This module declares none of them.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `private_dns_resolver_id` | `string` — a Resource **ID** | `terraform-azurerm-private-dns-resolver` → `id` |
| `location` | `string` | `terraform-azurerm-private-dns-resolver` → `location` |
| `subnet_id` | `string` | `terraform-azurerm-virtual-network` → a dedicated subnet's ID |
| `name` | `string` | Caller |

**Emits**

| Output | Description |
|---|---|
| `id` | Resource ID — emitted first, a valid RBAC scope, **and what a ruleset consumes** |
| `resource_group_name` / `subscription_id` | **Derived** from the resolver's ID, not configurable here |
| `subnet_id` / `virtual_network_name` | The dedicated subnet, and the network it sits in |
| `this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links` | The destroy-order constraint |

---

## 📚 Example Library

<details><summary><strong>1 · The smallest correct call</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}
```

> 💡 **Four inputs and no block.** There is nothing else to configure: an outbound endpoint has no address, no allocation method and no IP configuration at all.

</details>

<details><summary><strong>2 · 🔴 The shape difference from the inbound sibling</strong></summary>

```hcl
# THIS module — a FLAT subnet_id
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

# The INBOUND sibling — a required block, and a DIFFERENT subnet
module "resolver_inbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-inbound-endpoint.git?ref=v1.0.0"

  name                    = "inbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"

  ip_configurations = [{
    subnet_id = var.dns_inbound_subnet_id
  }]
}

output "not_interchangeable" {
  value = module.resolver_outbound.the_inbound_and_outbound_endpoints_do_not_share_a_shape # -> true
}
```

> 🔴 **A configuration cannot be moved between the two by changing only the `source`.** The resources are named as a pair and look interchangeable, which is exactly why a call written from memory gets this wrong.

</details>

<details><summary><strong>3 · Why there is no address to read</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

output "there_is_nothing_to_publish" {
  value = module.resolver_outbound.this_endpoint_has_no_ip_address_of_its_own # -> true
}
```

> ℹ️ **Microsoft is explicit:** an outbound endpoint is associated with a subnet but is *not* provisioned with an IP address the way an inbound endpoint is. Nothing outside Terraform is ever configured with a value from this module — which is the substantive difference from the inbound endpoint, not merely a schema one.

</details>

<details><summary><strong>4 · 🔴 The destroy-order constraint, handled for free</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

# In the SAME configuration, so Terraform knows the order.
module "resolver_ruleset" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset.git?ref=v1.0.0"

  name                = "onprem-forwarding"
  resource_group_name = var.resource_group_name
  location            = "eastus"

  private_dns_resolver_outbound_endpoint_ids = [module.resolver_outbound.id]
}
```

> ✅ **The ruleset's dependency on this module's `id` is what makes `terraform destroy` work.** Terraform destroys in reverse dependency order, so the ruleset goes first and the endpoint's delete then succeeds.
>
> 🔴 **Split them across configurations and it breaks.** Azure refuses to delete an outbound endpoint while a ruleset is attached; a separate state file has no dependency to reverse, so the destroy fails with a conflict no plan predicted. **Raising the `delete` timeout does not help — the ordering is the fix.**

</details>

<details><summary><strong>5 · Two endpoints, two subnets — never one</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id   # 10.10.0.16/28
}

module "resolver_inbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-inbound-endpoint.git?ref=v1.0.0"

  name                    = "inbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"

  ip_configurations = [{ subnet_id = var.dns_inbound_subnet_id }]  # 10.10.0.0/28
}

check "the_subnets_are_not_shared" {
  assert {
    condition     = module.resolver_outbound.subnet_id != module.resolver_inbound.subnet_id
    error_message = "Azure forbids two DNS resolver endpoints sharing a subnet."
  }
}
```

> 🔴 **Azure forbids two DNS resolver endpoints sharing a subnet**, and forbids the subnet being used for anything else. Two endpoints therefore mean two dedicated `/28`s minimum — and the `check` block states the rule rather than trusting two variable names to differ.

</details>

<details><summary><strong>6 · Anchored ID checks</strong></summary>

```hcl
# REJECTED — this is the ENDPOINT's own ID, not the resolver's
#   private_dns_resolver_id = ".../dnsResolvers/pdr-hub/outboundEndpoints/outbound-eastus"

# REJECTED — a bare name
#   private_dns_resolver_id = "pdr-hub-eastus"

# REJECTED — a VNet ID where a SUBNET ID belongs
#   subnet_id = ".../virtualNetworks/vnet-hub"

# REJECTED — a resolver ID where a SUBNET ID belongs
#   subnet_id = ".../dnsResolvers/pdr-hub-eastus"
```

> 🔒 **Both ID checks are anchored with `$` on purpose.** An outbound endpoint's ID extends the resolver's ID with `/outboundEndpoints/<name>`, so an unanchored pattern would accept the child where the parent is wanted.

</details>

<details><summary><strong>7 · Reading where the endpoint will actually land</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

output "where_it_lands" {
  value = {
    resource_group = module.resolver_outbound.resource_group_name
    subscription   = module.resolver_outbound.subscription_id
    resolver       = module.resolver_outbound.private_dns_resolver_name
    vnet           = module.resolver_outbound.virtual_network_name
  }
}
```

> ℹ️ **None of the first three is an input.** This resource has no `resource_group_name` argument, so the module decomposes the resolver's ID to show a caller where the endpoint is going. `has_no_resource_group_name_of_its_own` records why.

</details>

<details><summary><strong>8 · The sanity check that is necessary but not sufficient</strong></summary>

```hcl
module "mismatched" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.hub_resolver_id      # subscription A
  location                = "eastus"
  subnet_id               = var.spoke_subnet_id      # subscription B
}

check "the_subnet_is_at_least_in_the_right_subscription" {
  assert {
    condition     = module.mismatched.subnet_is_in_the_resolvers_subscription
    error_message = "The subnet is in a different subscription from the resolver, which cannot work."
  }
}
```

> ⚠️ **`false` is certain to fail; `true` is merely not obviously wrong.** Azure requires the subnet to be inside the resolver's *own virtual network* — a stricter condition this module cannot see, because a resolver's Resource ID does not name its virtual network.

</details>

<details><summary><strong>9 · What replacement actually costs</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id

  # A tag edit is the ONLY change that does not replace this endpoint.
  tags = { owner = "network-team" }
}

output "what_you_can_change_freely" {
  value = module.resolver_outbound.tags_are_the_only_field_that_updates_in_place # -> true
}

output "and_what_replacement_costs" {
  value = module.resolver_outbound.recreating_this_endpoint_interrupts_conditional_forwarding_out_of_azure # -> true
}
```

> 🔴 **Replacing this endpoint is a multi-step operation, not a single apply.** The ruleset has to be detached first — because Azure will not delete an attached endpoint — and while it is detached the forwarding rules do not apply, so queries for the forwarded namespaces fall back to Azure DNS and fail.
>
> ⚠️ `lifecycle` is not available to a caller of a module, so `prevent_destroy` is not an option. A `CanNotDelete` management lock on the resolver is the nearest control, and it prevents deletion rather than replacement.

</details>

<details><summary><strong>10 · Two rulesets on one endpoint — the limit people meet first</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

module "ruleset_corp" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset.git?ref=v1.0.0"

  name                                       = "corp-forwarding"
  resource_group_name                        = var.resource_group_name
  location                                   = "eastus"
  private_dns_resolver_outbound_endpoint_ids = [module.resolver_outbound.id]
}

module "ruleset_partner" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset.git?ref=v1.0.0"

  name                                       = "partner-forwarding"
  resource_group_name                        = var.resource_group_name
  location                                   = "eastus"
  private_dns_resolver_outbound_endpoint_ids = [module.resolver_outbound.id]
}

# A THIRD ruleset on the same endpoint would be rejected by Azure.
output "the_reciprocal_limits" {
  value = module.resolver_outbound.azure_permits_five_outbound_endpoints_per_resolver_and_two_rulesets_per_endpoint # -> true
}
```

> ⚠️ **Two published limits that bind in opposite directions:** five outbound endpoints per resolver, and at most two rulesets per endpoint. The second is the one met first, because a ruleset is the thing you add repeatedly. Neither is enforceable by an input on this module — both bind on the composition.
>
> 🔴 And note that **both** of these rulesets must be destroyed before this endpoint can be.

</details>

<details><summary><strong>11 · Several endpoints from one map</strong></summary>

```hcl
locals {
  outbound_endpoints = {
    primary   = "snet-dns-outbound-a"
    secondary = "snet-dns-outbound-b"
  }
}

module "resolver_outbound" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"
  for_each = local.outbound_endpoints

  name                    = "outbound-${each.key}"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_subnet_ids[each.value]

  tags = { role = each.key }
}

output "endpoint_ids_for_rulesets" {
  value = { for k, m in module.resolver_outbound : k => m.id }
}
```

> 💡 Keyed by role, so adding a third never re-indexes the first two. **Each needs its own dedicated subnet**, and the published limit is five per resolver.

</details>

<details><summary><strong>12 · Scoping write access</strong></summary>

```hcl
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = var.private_dns_resolver_id
  location                = "eastus"
  subnet_id               = var.dns_outbound_subnet_id
}

module "endpoint_admin" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.resolver_outbound.id

  role_assignments = {
    network_team = {
      role_definition_name = "Network Contributor"
      principal_id         = var.network_team_object_id
    }
  }
}
```

> 🔒 Scoped to the endpoint itself rather than the resolver.
>
> ⚠️ **A grant on the endpoint is not sufficient to create one.** Attaching an endpoint to a subnet needs `Microsoft.Network/virtualNetworks/subnets/join/action` on the **subnet**, which lives in a different resource tree.

</details>

<details><summary><strong>13 · 🏗️ End-to-end composition</strong></summary>

Resource group → VNet with two dedicated subnets → resolver → both endpoints → the ruleset that gives the outbound endpoint a purpose.

```hcl
module "resource_group" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-network-hub"
  location = "eastus"
}

module "hub_vnet" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-network.git?ref=v1.0.0"

  name                = "vnet-hub"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location
  address_space       = ["10.10.0.0/16"]

  subnets = {
    "snet-dns-inbound" = {
      address_prefixes = ["10.10.0.0/28"]
      delegations = [{
        name               = "dnsResolvers"
        service_delegation = { name = "Microsoft.Network/dnsResolvers" }
      }]
    }
    "snet-dns-outbound" = {
      address_prefixes = ["10.10.0.16/28"]
      delegations = [{
        name               = "dnsResolvers"
        service_delegation = { name = "Microsoft.Network/dnsResolvers" }
      }]
    }
  }
}

module "dns_resolver" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver.git?ref=v1.0.0"

  name                = "pdr-hub-eastus"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location
  virtual_network_id  = module.hub_vnet.id
}

# Outbound: a flat subnet_id, its own dedicated subnet, no address of its own.
module "resolver_outbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-outbound-endpoint.git?ref=v1.0.0"

  name                    = "outbound-eastus"
  private_dns_resolver_id = module.dns_resolver.id
  location                = module.dns_resolver.location
  subnet_id               = module.hub_vnet.subnet_ids["snet-dns-outbound"]

  tags = { workload = "hybrid-dns" }
}

# Inbound: a required block, and the OTHER subnet.
module "resolver_inbound" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-inbound-endpoint.git?ref=v1.0.0"

  name                    = "inbound-eastus"
  private_dns_resolver_id = module.dns_resolver.id
  location                = module.dns_resolver.location

  ip_configurations = [{
    subnet_id                    = module.hub_vnet.subnet_ids["snet-dns-inbound"]
    private_ip_allocation_method = "Static"
    private_ip_address           = "10.10.0.8"
  }]

  tags = { workload = "hybrid-dns" }
}

# The ruleset is what gives the outbound endpoint a purpose - AND what must be
# destroyed before the endpoint can be. Keeping both here is what makes destroy work.
module "resolver_ruleset" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset.git?ref=v1.0.0"

  name                = "onprem-forwarding"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location

  private_dns_resolver_outbound_endpoint_ids = [module.resolver_outbound.id]

  tags = { workload = "hybrid-dns" }
}

output "configure_on_prem_forwarders_with_this" {
  value = module.resolver_inbound.private_ip_address
}

check "the_subnets_are_not_shared" {
  assert {
    condition     = module.resolver_outbound.subnet_id != module.resolver_inbound.subnet_id
    error_message = "Azure forbids two DNS resolver endpoints sharing a subnet."
  }
}

check "the_ruleset_is_attached_to_this_endpoint" {
  assert {
    condition     = contains(module.resolver_ruleset.private_dns_resolver_outbound_endpoint_ids, module.resolver_outbound.id)
    error_message = "The ruleset does not reference this outbound endpoint, so its rules will not apply to it."
  }
}
```

> 🔴 **The ruleset alone is not enough to make forwarding work** — a virtual-network link is also required, and that is a separate module: `terraform-azurerm-private-dns-resolver-virtual-network-link`. Without at least one link the rules exist and are never consulted.
>
> ✅ **Destroy order is correct here for free**, because the ruleset depends on this module's `id`.

</details>

<details><summary><strong>14 · What gets rejected, and why each rejection is worth having</strong></summary>

```hcl
# Each of these fails at plan time.

# The endpoint's own ID where the resolver's belongs — the check is anchored
#   private_dns_resolver_id = ".../dnsResolvers/pdr-hub/outboundEndpoints/outbound-eastus"

# A bare name where a Resource ID belongs
#   private_dns_resolver_id = "pdr-hub-eastus"

# A VNet ID, or a resolver ID, where a SUBNET ID belongs
#   subnet_id = ".../virtualNetworks/vnet-hub"
#   subnet_id = ".../dnsResolvers/pdr-hub-eastus"

# A region DISPLAY name where a short name belongs
#   location = "East US"

# A Resource ID where a NAME belongs
#   name = ".../outboundEndpoints/outbound-eastus"

# A malformed duration
#   timeouts = { create = "30 minutes" }
```

> 🔒 Each is a value **Azure or the provider would take and then fail on**. None of them is a constraint invented here — and note what is deliberately *not* rejected: no name grammar is enforced, because Azure publishes none for this resource.

</details>

---

## 📥 Inputs

**Required (4):** `name`, `private_dns_resolver_id`, `subnet_id`, `location`. **Tail (2):** `tags`, `timeouts`.

<details><summary><strong>Full input schemas</strong></summary>

| Name | Type | Default | Notes |
|---|---|---|---|
| `name` | `string` | — | **Force-new.** Non-empty; a Resource ID is rejected |
| `private_dns_resolver_id` | `string` | — | **Force-new.** An anchored resolver ID; the child endpoint ID is rejected |
| `subnet_id` | `string` | — | **Force-new. FLAT**, unlike the inbound sibling's block. A dedicated, delegated subnet |
| `location` | `string` | — | **Force-new.** A region short name |
| `tags` | `map(string)` | `{}` | **The only field that updates in place** |
| `timeouts` | `object` | `null` | All four operations; `delete` is the one worth raising |

</details>

---

## 🧾 Outputs

| Output | Type | Notes |
|---|---|---|
| `id` | `string` | Resource ID. **First.** A valid RBAC scope, and **what a ruleset consumes** |
| `name` | `string` | Trimmed. Force-new |
| `private_dns_resolver_id` / `private_dns_resolver_name` | `string` | The parent, echoed and decomposed |
| `resource_group_name` / `subscription_id` | `string` | **Derived** from the resolver's ID — not configurable here |
| `location` | `string` | Lower-cased |
| `subnet_id` / `subnet_name` / `virtual_network_name` | `string` | The dedicated subnet, and the network it sits in |
| `subnet_is_in_the_resolvers_subscription` | `bool` | **Necessary, not sufficient** |
| `this_endpoint_has_no_ip_address_of_its_own` | `bool` | Constant `true` |
| `the_inbound_and_outbound_endpoints_do_not_share_a_shape` | `bool` | Constant `true` — **read this** |
| `this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links` | `bool` | Constant `true` — **read this** |
| `tags_are_the_only_field_that_updates_in_place` | `bool` | Constant `true` |
| `recreating_this_endpoint_interrupts_conditional_forwarding_out_of_azure` | `bool` | Constant `true` |
| `the_region_must_match_the_parent_resolver` | `bool` | Constant `true` |
| `the_subnet_must_be_delegated_to_the_dns_resolver_service_and_shared_with_nothing` | `bool` | Constant `true` |
| `azure_permits_five_outbound_endpoints_per_resolver_and_two_rulesets_per_endpoint` | `bool` | Constant `true` |
| `ipv6_subnets_are_not_supported` | `bool` | Constant `true` |
| `has_no_resource_group_name_of_its_own` | `bool` | Constant `true` |
| `accepts_no_credential` | `bool` | Constant `true` |

Nothing here is sensitive.

---

## 🧠 Architecture Notes

**The interesting facts about this resource are all outside its schema.** Four inputs, no blocks, no computed attributes beyond the Resource ID — and yet three constraints that will each cost someone an afternoon: the shape difference from its sibling, the deletion ordering, and the fact that the endpoint on its own does nothing at all.

**The deletion ordering is the one to internalise.** Microsoft states that an outbound endpoint cannot be deleted until the forwarding ruleset attached to it, and every virtual-network link beneath that ruleset, has been deleted first. In a single Terraform configuration this is free: the ruleset references this module's `id`, Terraform destroys in reverse dependency order, and the endpoint's delete happens last. Split them across states — or create the ruleset by hand — and the destroy fails with an Azure conflict that no plan predicted. **The `delete` timeout is not the lever; the ordering is.** And since every field but `tags` is force-new, this applies to ordinary *changes* too: a subnet change means detach the ruleset, replace the endpoint, re-attach.

**It has no address, and that is a real difference rather than a schema quirk.** An inbound endpoint is a listener with an IP that on-premises forwarders are configured with. An outbound endpoint is an egress path: associated with a subnet, given no address, consumed only by a ruleset's `id`. Nothing outside Terraform is ever configured from this module's outputs.

**Placement is inherited.** The endpoint's Resource ID is the resolver's plus `/outboundEndpoints/<name>`, so there is no `resource_group_name` argument. The module decomposes the resolver ID so a caller can see where the endpoint lands. The sibling **ruleset** takes its own resource group, so the three resolver children are not one clone set.

**The checks stop where visibility stops.** The subnet must be dedicated, delegated to `Microsoft.Network/dnsResolvers`, `/28` to `/24`, IPv4-only, and inside the resolver's own virtual network. None of that is derivable from a subnet Resource ID, so the module validates the ID's shape, emits `subnet_is_in_the_resolvers_subscription` as the one cross-field check it genuinely can make, and states the rest as constants rather than approximating them.

---

## 🧱 Design Principles

There is no public-access toggle, TLS floor, encryption option or credential on this resource, so **the secure-by-default rule has nothing to act on**. The discipline goes into being strict about values and honest about what cannot be seen.

| Concern | This module's position | Why |
|---|---|---|
| Resource IDs | **Anchored with `$`** | A child ID extends the parent's path and would otherwise be accepted |
| `subnet_id` | Subnet-shaped ID enforced | A VNet ID and a resolver ID are both plausible wrong values |
| `name` | Non-empty and not an ID; **no grammar invented** | Azure publishes no name pattern for this resource |
| Subnet delegation, size, exclusivity | **Documented, not checked** | Not derivable from a Resource ID |
| Region match with the resolver | **Documented, not checked** | A resolver ID does not carry its region |
| `location` | Short-name form enforced | A display name is the probable mistake |
| Deletion ordering | **A constant output, plus a worked example** | Invisible in a plan; the composition is the fix |
| Force-new reality | **Two constant outputs** | Consequential and not inferable from any field |
| Secrets | **None accepted or emitted** | `accepts_no_credential` is constant `true` |

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — never a branch. This module is **plan-only** in this library: a human applies from CI.

---

## 🧪 Testing

What the offline gate covers:

- `terraform validate` — the configuration parses, types resolve, every reference exists.
- `terraform fmt -check` — canonical formatting.
- `terraform console` with a `.tfvars` file — **this is what exercises the 9 validation blocks.** `terraform validate` on a *calling* configuration does not fire a module's variable validations; a root-module console session does. Every block is reachable and was reached.

What only a real `plan`, `apply` or `destroy` against Azure exercises:

- That the subnet is delegated to `Microsoft.Network/dnsResolvers`, dedicated, and inside the resolver's virtual network.
- That the region matches the resolver's.
- 🔴 **The deletion ordering** — which is a `destroy`-time behaviour and cannot be reached by any static check.

⚠️ **A short error list is not proof a check is missing.** Terraform skips a validation whose referenced variable has already failed, so fix the first fault and re-run before concluding a rule is absent.

---

## 💬 Example Output

```console
$ terraform output
id                        = "/subscriptions/.../resourceGroups/rg-network-hub/providers/Microsoft.Network/dnsResolvers/pdr-hub-eastus/outboundEndpoints/outbound-eastus"
name                      = "outbound-eastus"
private_dns_resolver_name = "pdr-hub-eastus"
resource_group_name       = "rg-network-hub"
subscription_id           = "00000000-0000-0000-0000-000000000000"
location                  = "eastus"
subnet_name               = "snet-dns-outbound"
virtual_network_name      = "vnet-hub"
subnet_is_in_the_resolvers_subscription = true
this_endpoint_has_no_ip_address_of_its_own = true
the_inbound_and_outbound_endpoints_do_not_share_a_shape = true
this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links = true
tags_are_the_only_field_that_updates_in_place = true
accepts_no_credential     = true
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `terraform destroy` fails deleting the endpoint | A forwarding ruleset is still attached, or a virtual-network link still exists under it | Destroy the ruleset and its links first. In one configuration this is automatic; across states it is not. **A longer `delete` timeout will not help** |
| `Unsupported argument: ip_configurations` | You copied the **inbound** endpoint's call | This resource takes a flat `subnet_id`. See `the_inbound_and_outbound_endpoints_do_not_share_a_shape` |
| `private_dns_resolver_id must be a full Private DNS Resolver Resource ID` on a value that looks right | You passed the **endpoint's** ID; the check is anchored | Pass the resolver's ID. The docs mis-name this field |
| `SubnetMissingRequiredDelegation` or similar at apply | The subnet is not delegated to `Microsoft.Network/dnsResolvers` | Delegate it. Not checked here — a Resource ID does not carry delegation |
| Apply fails saying the subnet is in use | The inbound endpoint already uses it | Give each endpoint its own dedicated subnet |
| A third ruleset on this endpoint is rejected | Azure permits two rulesets per outbound endpoint | Documented, not enforced — the limit binds on the composition |
| Forwarding does not happen although the ruleset exists | A ruleset needs a **virtual-network link** to take effect | Add one with `terraform-azurerm-private-dns-resolver-virtual-network-link` |
| Conditional forwarding broke after an unrelated-looking change | Every field but `tags` is force-new, so the endpoint was replaced | Check `tags_are_the_only_field_that_updates_in_place` |
| `location must be an Azure region short name` | A display name like `"East US"` | Use `eastus` |
| Apply fails with a region mismatch | The endpoint's region differs from the resolver's | They must match. Not checked here |
| No output carries an IP address | There is none — by design | See `this_endpoint_has_no_ip_address_of_its_own` |

---

## 🔗 Related Docs

- [`azurerm_private_dns_resolver_outbound_endpoint`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_resolver_outbound_endpoint) — ⚠️ its `private_dns_resolver_id` description is a copy-paste error
- [What is Azure DNS Private Resolver?](https://learn.microsoft.com/azure/dns/dns-private-resolver-overview) — the published limits, the subnet restrictions, and the outbound-endpoint deletion rule
- [Azure DNS Private Resolver endpoints and rulesets](https://learn.microsoft.com/azure/dns/private-resolver-endpoints-rulesets)
- [Resolve Azure and on-premises domains](https://learn.microsoft.com/azure/dns/private-resolver-hybrid-dns)
- Sibling modules: `terraform-azurerm-private-dns-resolver`, `terraform-azurerm-private-dns-resolver-inbound-endpoint`, `terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset`, `terraform-azurerm-virtual-network`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
