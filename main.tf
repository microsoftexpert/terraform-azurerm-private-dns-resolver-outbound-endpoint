locals {
  name                    = trimspace(var.name)
  private_dns_resolver_id = trimspace(var.private_dns_resolver_id)
  subnet_id               = trimspace(var.subnet_id)
  location                = lower(trimspace(var.location))

  # The parent resolver's ID decomposed. The endpoint inherits the resolver's resource group and
  # subscription - it has no resource_group_name argument of its own - so the only way a caller can
  # see where this endpoint will actually land is to take it apart here. try() is the right tool for
  # an out-of-range index, which it genuinely catches.
  resolver_id_parts         = split("/", local.private_dns_resolver_id)
  subscription_id           = try(local.resolver_id_parts[2], null)
  resource_group_name       = try(local.resolver_id_parts[4], null)
  private_dns_resolver_name = try(local.resolver_id_parts[8], null)

  # The subnet's ID decomposed, so the virtual network it belongs to is visible at plan time.
  subnet_id_parts       = split("/", local.subnet_id)
  subnet_subscription   = try(local.subnet_id_parts[2], null)
  subnet_resource_group = try(local.subnet_id_parts[4], null)
  virtual_network_name  = try(local.subnet_id_parts[8], null)
  subnet_name           = try(local.subnet_id_parts[10], null)

  # Azure requires the endpoint's subnet to be inside the virtual network the parent resolver
  # references. This module cannot see that virtual network, but it CAN see whether the subnet and
  # the resolver at least share a subscription - and a mismatch there is certain to fail.
  subnet_is_in_the_resolvers_subscription = local.subnet_subscription == local.subscription_id
}

resource "azurerm_private_dns_resolver_outbound_endpoint" "this" {
  name                    = local.name
  private_dns_resolver_id = local.private_dns_resolver_id
  subnet_id               = local.subnet_id
  location                = local.location

  tags = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
