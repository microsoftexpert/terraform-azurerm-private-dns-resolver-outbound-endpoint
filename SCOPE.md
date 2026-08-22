# SCOPE — `terraform-azurerm-private-dns-resolver-outbound-endpoint`

## Design intent

Creates one **outbound endpoint** on an existing Azure Private DNS Resolver: the egress path by which Azure
clients reach an external DNS server through a forwarding ruleset. Six inputs, one resource, no children, no
credential anywhere.

It is the smallest resource in this sub-family by schema and the one with the most that is not in its schema:

1. 🔴 **`subnet_id` is FLAT here and NESTED on the inbound sibling.** That module takes a required
   `ip_configurations` block with a maximum of one entry, an optional address and an allocation method. This one
   takes the subnet directly and has **no IP address at all** — Microsoft is explicit that an outbound endpoint is
   associated with a subnet but is not provisioned with an address the way an inbound endpoint is. The two are
   named as a pair, look interchangeable, and are not: a configuration cannot move between them by changing only
   the `source`.
2. 🔴 **It cannot be deleted until its forwarding ruleset — and every virtual-network link beneath that ruleset —
   has been deleted first.** Inside one Terraform configuration the ruleset's dependency on this module's `id`
   gives the destroy the right order for free. Across configurations it does not, and the failure names an Azure
   conflict that no plan predicted. **Raising the `delete` timeout does not help; the ordering is the fix.**
3. 🔴 **Every argument except `tags` is force-new**, and the provider's update path tests for a change to `tags`
   and nothing else. Combined with the deletion rule, a subnet change is a multi-step operation rather than one
   apply: detach the ruleset, replace the endpoint, re-attach.
4. 🔴 **There is no `resource_group_name` argument.** The endpoint inherits the resolver's. The sibling
   **ruleset** module *does* take one, so the three resolver children are not one clone set.

## In scope

| Resource / block | Cardinality |
|---|---|
| `azurerm_private_dns_resolver_outbound_endpoint.this` | single |
| `timeouts` | 0–1, all four operations (`update` governs a tag change and nothing else) |

**This module owns exactly one resource type.** It does not create the resolver, the virtual network, the subnet,
the subnet's delegation, the ruleset, or anything the rules forward to.

## Out of scope / consumed by id

| Not created here | Owned by |
|---|---|
| **The Private DNS Resolver** | `terraform-azurerm-private-dns-resolver` — referenced by **Resource ID** |
| **The virtual network and the subnet** | `terraform-azurerm-virtual-network`. 🔴 The subnet must be **dedicated and delegated to `Microsoft.Network/dnsResolvers`**, and this module cannot verify either |
| **The inbound endpoint** | `terraform-azurerm-private-dns-resolver-inbound-endpoint` — a **different shape**, and it needs its own separate subnet |
| 🔴 **The forwarding ruleset that gives this endpoint a purpose** | `terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset`, which consumes this module's **`id`**. Without one, this endpoint forwards nothing — and **with** one, this endpoint cannot be deleted until it goes |
| **The forwarding rules, and the virtual-network links** | `azurerm_private_dns_resolver_forwarding_rule` and `azurerm_private_dns_resolver_virtual_network_link` — **neither is authored in this library yet**. The rules do the work; the links are what make anything consult them |
| **The external DNS servers queries are forwarded to** | Outside Azure entirely |
| The resource group | 🔴 **Not selectable.** Inherited from the resolver |

## Consumes

| Input | Type | Source module |
|---|---|---|
| `private_dns_resolver_id` | Resource **ID** | `terraform-azurerm-private-dns-resolver` → **`id`** |
| `location` | region short name | `terraform-azurerm-private-dns-resolver` → **`location`** |
| `subnet_id` | subnet Resource **ID** | `terraform-azurerm-virtual-network` → a **dedicated** subnet's ID, different from the inbound endpoint's |
| `name` | endpoint name | Caller |

⚠️ **Both ID checks are anchored with `$`.** An outbound endpoint's own ID extends the resolver's ID with
`/outboundEndpoints/<name>`, so an unanchored pattern would accept the child where the parent is wanted.

## 🔑 Required Azure RBAC Roles / Permissions

| Principal | Permission | Scope | Why |
|---|---|---|---|
| The Terraform identity | **`Private DNS Zone Contributor`**, or `Network Contributor` | The resolver, or its resource group | Managing resolver endpoints |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/write` | The resolver | Create — **and every replacement**, which is every change but a tag change |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/read` | The resolver | Refresh and plan |
| The Terraform identity | `Microsoft.Network/dnsResolvers/outboundEndpoints/delete` | The resolver | Destroy — 🔴 **and it fails while a ruleset is attached, whatever role is held** |
| 🔴 The Terraform identity | `Microsoft.Network/virtualNetworks/subnets/join/action` | **The subnet** | Attaching the endpoint to the subnet. **A permission on the resolver alone is not enough**, and the subnet may be in a different resource group |
| Whoever attaches a ruleset | `Microsoft.Network/dnsResolvers/outboundEndpoints/join/action` | **This endpoint** | A ruleset in another resource group or subscription still needs permission on the endpoint it references |

✅ **Plan access is NOT credential access here.** Every input is a name, a Resource ID, a region or a tag map, and
there is no computed attribute beyond the Resource ID. Nothing in this module is sensitive.

🔴 **The security question for this resource is egress.** An outbound endpoint is the path by which DNS queries
leave Azure for a server someone else controls. **What** is forwarded is decided by the rules inside a ruleset —
a different resource with a different permission — but this endpoint is what makes any of it reachable.

## Azure Prerequisites

- **`Microsoft.Network` registered** on the subscription.
- **An existing Private DNS Resolver**, referenced by Resource ID.
- 🔴 **A dedicated subnet** that is **delegated to `Microsoft.Network/dnsResolvers`**, used for no other service,
  **/28 to /24**, and **inside the virtual network the parent resolver references**. None of this is derivable
  from a subnet Resource ID.
- 🔴 **A different subnet from the inbound endpoint's** — Azure forbids two DNS resolver endpoints sharing one.
- ⚠️ **An IPv4-only subnet.** Azure DNS Private Resolver does not support IPv6-enabled subnets.
- **Room within the published limits**: five outbound endpoints per resolver, and at most **two rulesets**
  referencing any one endpoint.
- 🔴 **A destroy plan that removes the ruleset and its virtual-network links first**, which comes for free only if
  the ruleset is in the same Terraform configuration.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID: the resolver's ID plus `/outboundEndpoints/<name>`. Emitted first, a valid RBAC scope, and **the value a ruleset consumes** | `terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset`, role assignments |
| `name` | The endpoint's name, trimmed. Force-new | Audit |
| `private_dns_resolver_id` / `private_dns_resolver_name` | The parent, echoed and decomposed | `check` blocks |
| `resource_group_name` / `subscription_id` | 🔴 **Derived from the resolver's ID — not configurable here** | **Design review** |
| `location` | Lower-cased. Force-new | `check` blocks |
| `subnet_id` / `subnet_name` / `virtual_network_name` | The dedicated subnet, and the network it sits in | **`check` blocks** (the no-shared-subnet rule) |
| `subnet_is_in_the_resolvers_subscription` | Derived — **necessary, not sufficient** | **`check` blocks** |
| `this_endpoint_has_no_ip_address_of_its_own` | Constant `true` | Design review |
| `the_inbound_and_outbound_endpoints_do_not_share_a_shape` | Constant `true` | **Anyone writing a call from memory** |
| `this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links` | Constant `true` | **Read this** |
| `tags_are_the_only_field_that_updates_in_place` | Constant `true` | **Change review** |
| `recreating_this_endpoint_interrupts_conditional_forwarding_out_of_azure` | Constant `true` | **Change review** |
| `the_region_must_match_the_parent_resolver` | Constant `true` | Design review |
| `the_subnet_must_be_delegated_to_the_dns_resolver_service_and_shared_with_nothing` | Constant `true` | **Prerequisite review** |
| `azure_permits_five_outbound_endpoints_per_resolver_and_two_rulesets_per_endpoint` | Constant `true` | Capacity review |
| `ipv6_subnets_are_not_supported` | Constant `true` | Design review |
| `has_no_resource_group_name_of_its_own` | Constant `true` | Design review |
| `accepts_no_credential` | Constant `true` | Security review |

## Provider gotchas

- 🔴 **`subnet_id` is a flat top-level argument here**, where the inbound endpoint carries its subnet inside a
  required `ip_configurations` block. *(Provider Go source at the pinned tag, both resources compared.)*
- 🔴 **`Attributes()` returns an empty map and there is no address field at all** — no `private_ip_address`, no
  allocation method. Microsoft confirms the behavioural reason: an outbound endpoint is associated with a subnet
  but is not provisioned with an IP address. *(Provider Go source; Microsoft Learn.)*
- 🔴 **The Update function tests `HasChange("tags")` and nothing else**, then re-sends the object it just read.
  `name`, `private_dns_resolver_id`, `subnet_id` and `location` are all force-new. *(Provider Go source, Update
  body.)*
- 🔴 **An outbound endpoint cannot be deleted while a DNS forwarding ruleset is attached, or while virtual-network
  links exist beneath that ruleset.** *(Microsoft Learn, outbound endpoint restrictions.)*
- 🔴 **No `resource_group_name` argument.** The ID is constructed from the parsed resolver ID's subscription,
  resource group and resolver name plus the endpoint name. *(Provider Go source, Create body.)*
- ⚠️ **The published documentation mis-describes `private_dns_resolver_id`** as "the ID of the Private DNS
  Resolver Outbound Endpoint". It is the resolver's ID; the provider validates it as one. The same copy-paste
  error appears on the inbound endpoint's page. *(Provider docs at the pinned tag, cross-checked against the
  schema's validator.)*
- ⚠️ **`name`'s only validator is non-empty.** Azure publishes no name grammar for this resource. *(Provider Go
  source; Microsoft Learn.)*
- ⚠️ **`location` is `commonschema.Location()`: required and force-new.** A `ForceNew` grep under-reports here
  because the helper sets it internally. *(Provider Go source.)*
- ℹ️ **The published limits are reciprocal and bind in opposite directions**: five outbound endpoints per
  resolver, and at most two rulesets per outbound endpoint. Neither is enforceable by an input on this module.
  *(Microsoft Learn.)*

## Design decisions

- **The shape difference from the inbound sibling is emitted as a constant, not left to the reader.** The two
  resources are named as a pair and a call written from memory gets it wrong — which has already happened once in
  this library, in a forward citation that passed every structural gate. Saying it in an output makes it
  discoverable from the module rather than only from a README.
- **The deletion ordering is a constant output plus a worked example, because prose alone would not carry it.**
  It is a `destroy`-time behaviour that no static check can reach, it is invisible in every plan, and the remedy
  is a **composition** decision rather than an input: keep the ruleset in the same configuration so Terraform's
  reverse-dependency order does the work. The README says explicitly that the `delete` timeout is not the lever.
- **The `delete` timeout is nonetheless the one called out in the `timeouts` description**, because it is the
  operation most likely to be slow *and* the one most likely to fail — and a reader raising a timeout deserves to
  know it will not help with the ordering.
- **Both ID checks are anchored with `$`.** A child endpoint ID extends the resolver's path, and the `subnet_id`
  pattern rejects both a virtual-network ID and a resolver ID, which are the two plausible wrong values.
- **The resolver ID is decomposed into `resource_group_name`, `subscription_id` and `private_dns_resolver_name`.**
  None is an input, because this resource has no resource group of its own — so without this a caller cannot see
  where their endpoint lands.
- **`subnet_is_in_the_resolvers_subscription` is emitted as a necessary-not-sufficient check, and says so.** The
  real rule is virtual-network membership, which a resolver ID does not name. `false` is certain to fail; `true`
  proves only that the cheap mistake was avoided.
- **Azure's subnet rules are documented, not approximated.** Delegation, sizing, exclusivity, IPv4-only and
  virtual-network membership are all real and none is visible in a subnet Resource ID.
- **No name grammar is invented.** Azure publishes one for forwarding *rules* and none for this resource, so the
  module rejects an empty value and a Resource ID and stops there — the probable-mistake rule rather than a
  guessed character set.
- **`this_endpoint_has_no_ip_address_of_its_own` is emitted even though it is an absence.** A reader coming from
  the inbound module will look for the address output, and the honest answer is that there is nothing to publish
  — which is also the substantive difference between the two endpoints rather than a schema quirk.
- **No secret handling, stated explicitly.** `accepts_no_credential` is constant `true`, which is what lets the
  security section be about egress instead.
- **`tags` is carried; there is no `resource_group_name` to carry.** The universal tail is present in the half the
  resource actually exposes.
