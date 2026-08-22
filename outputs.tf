output "id" {
  value       = azurerm_private_dns_resolver_outbound_endpoint.this.id
  description = "The endpoint's Resource ID: the resolver's ID plus /outboundEndpoints/<name>. Emitted first, a valid RBAC scope, and the value a forwarding ruleset consumes - terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset takes a list of these."
}

output "name" {
  value       = local.name
  description = "The endpoint's name, trimmed. Force-new."
}

output "private_dns_resolver_id" {
  value       = local.private_dns_resolver_id
  description = "The parent resolver's Resource ID, trimmed. Force-new. Note that the provider's documentation mis-describes this field as the endpoint's own ID; it is the resolver's."
}

output "private_dns_resolver_name" {
  value       = local.private_dns_resolver_name
  description = "The parent resolver's name, taken from its Resource ID. Emitted because the endpoint inherits its parent's identity and a caller reading only this module's inputs cannot otherwise see which resolver it belongs to."
}

output "resource_group_name" {
  value       = local.resource_group_name
  description = "The resource group this endpoint lands in, taken from the parent resolver's Resource ID. THIS RESOURCE HAS NO resource_group_name ARGUMENT - it inherits the resolver's - so this is derived rather than configured, and it is emitted because a caller who assumed they could choose it needs to see that they cannot."
}

output "subscription_id" {
  value       = local.subscription_id
  description = "The subscription this endpoint lands in, taken from the parent resolver's Resource ID. Also not configurable here."
}

output "location" {
  value       = local.location
  description = "The endpoint's region, lower-cased. Force-new. Must match the parent resolver's region, which this module cannot verify - see the_region_must_match_the_parent_resolver."
}

output "subnet_id" {
  value       = local.subnet_id
  description = "The dedicated subnet the endpoint egresses from, trimmed. Force-new. A FLAT argument here, unlike the inbound endpoint's nested block - see the_inbound_and_outbound_endpoints_do_not_share_a_shape."
}

output "subnet_name" {
  value       = local.subnet_name
  description = "The subnet's name, taken from its Resource ID."
}

output "virtual_network_name" {
  value       = local.virtual_network_name
  description = "The virtual network holding the subnet, taken from the subnet's Resource ID. Worth reading against the parent resolver's own virtual network: Azure requires the endpoint's subnet to be inside the network the resolver references, and this module can show the name but cannot check the match."
}

output "subnet_is_in_the_resolvers_subscription" {
  value       = local.subnet_is_in_the_resolvers_subscription
  description = "True when the subnet's Resource ID and the resolver's Resource ID name the same subscription. This is a NECESSARY condition for the configuration to work, not a sufficient one - the subnet must be inside the resolver's own virtual network, which is a stricter requirement this module cannot see. False is certain to fail; true is merely not obviously wrong."
}

output "this_endpoint_has_no_ip_address_of_its_own" {
  value       = true
  description = "Constant true, and the substantive difference from the inbound endpoint rather than a mere schema difference. Microsoft states that an outbound endpoint is associated with a subnet but is not provisioned with an IP address the way an inbound endpoint is: it is an egress path for queries leaving Azure, not a listener anything sends queries to. That is why this resource has no ip_configurations block, no allocation method and no address to emit - and why nothing outside Terraform ever needs to be configured with a value from it."
}

output "the_inbound_and_outbound_endpoints_do_not_share_a_shape" {
  value       = true
  description = "Constant true, and worth stating because the two resources are named as a pair and look interchangeable. The inbound endpoint carries its subnet inside a REQUIRED ip_configurations block with a maximum of one entry, alongside an optional address and allocation method. This one takes a FLAT subnet_id and has no block at all. A configuration cannot be moved between the two sibling modules by changing only the source, and a forward citation written from memory gets this wrong."
}

output "this_endpoint_cannot_be_deleted_before_its_rulesets_and_their_links" {
  value       = true
  description = "Constant true, and the most consequential operational fact about this resource. Microsoft states plainly that an outbound endpoint cannot be deleted until the DNS forwarding ruleset attached to it, and every virtual-network link beneath that ruleset, has been deleted first. Where the ruleset lives in the same Terraform configuration, the implicit dependency on this module's id gives the destroy the right order for free. Where it does NOT - a separate configuration, a separate state file, or a ruleset created outside Terraform - the destroy fails, and the failure names an Azure conflict rather than anything a plan predicted. Raising the delete timeout does not help; the ordering is the fix."
}

output "tags_are_the_only_field_that_updates_in_place" {
  value       = true
  description = "Constant true. name, private_dns_resolver_id, subnet_id and location are all force-new, and the provider's update path tests for a change to tags and nothing else. So every edit except a tag edit destroys and recreates the endpoint - which, given the deletion ordering above, means a subnet change on a busy resolver is a multi-step operation rather than a single apply."
}

output "recreating_this_endpoint_interrupts_conditional_forwarding_out_of_azure" {
  value       = true
  description = "Constant true, and the consequence of the previous two facts together. An outbound endpoint is the path by which Azure clients reach an external DNS server through a forwarding ruleset. Replacing it requires the ruleset to be detached first, and while it is detached the rules do not apply - so queries for the forwarded namespaces fall back to Azure-provided DNS and fail rather than resolving. A plan shows an ordinary replacement and says none of this."
}

output "the_region_must_match_the_parent_resolver" {
  value       = true
  description = "Constant true. Azure requires a resolver to reference a virtual network in the resolver's own region, and this endpoint's subnet must be inside that virtual network - so the resolver, the network, the subnet and this endpoint are all one region. The location argument is nonetheless required and force-new here, and a resolver's Resource ID does not carry its region, so this module cannot verify the match. Stated rather than approximated."
}

output "the_subnet_must_be_delegated_to_the_dns_resolver_service_and_shared_with_nothing" {
  value       = true
  description = "Constant true, and the prerequisite most likely to be missed. Microsoft requires the subnet to be delegated to Microsoft.Network/dnsResolvers, forbids using it for any other service, and forbids two DNS resolver endpoints sharing one - so an inbound and an outbound endpoint need two separate subnets. The subnet must also be between /28 and /24. None of this is visible from a subnet Resource ID, so none of it is checked here."
}

output "azure_permits_five_outbound_endpoints_per_resolver_and_two_rulesets_per_endpoint" {
  value       = true
  description = "Constant true, and two published limits that bind in opposite directions. A resolver may carry five outbound endpoints; each outbound endpoint may be referenced by at most two DNS forwarding rulesets. A single module instance creates one endpoint, so neither limit is something an input here could validate - they bind on the caller's composition. The second is the one people meet first, because a ruleset is the thing you add repeatedly."
}

output "ipv6_subnets_are_not_supported" {
  value       = true
  description = "Constant true. Azure DNS Private Resolver does not support IPv6-enabled subnets. A caller who has otherwise standardised on dual-stack subnets needs a separate IPv4-only subnet for this endpoint."
}

output "has_no_resource_group_name_of_its_own" {
  value       = true
  description = "Constant true. The endpoint's Resource ID is built from the parent resolver's ID plus the endpoint name, so its resource group and subscription come from the resolver and there is no argument to set them. That is a real property of the resource rather than an omission here, and it is emitted because the sibling ruleset module DOES take a resource_group_name - so the family is not uniform."
}

output "accepts_no_credential" {
  value       = true
  description = "Constant true. Every input is a name, a Resource ID, a region or a tag map, and there is no computed attribute beyond the Resource ID. Nothing here is sensitive, so plan access to this module is not credential access. The security question for this resource is not secrecy but egress: an outbound endpoint is the path by which DNS queries leave Azure for a server someone else controls."
}
