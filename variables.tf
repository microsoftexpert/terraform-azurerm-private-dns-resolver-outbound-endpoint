variable "name" {
  description = <<-EOT
    Name of the outbound endpoint. Force-new.

    The provider's only check is that the value be non-empty, so the shape rules below catch the
    probable mistake rather than a documented grammar: a Resource ID passed where a name belongs.
    Azure publishes no name pattern for this resource, so no character set is invented here.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or whitespace."
  }

  validation {
    condition     = !can(regex("/", var.name))
    error_message = "name must be the endpoint's name only, not a Resource ID - the value contains a slash."
  }
}

variable "private_dns_resolver_id" {
  description = <<-EOT
    Resource ID of the parent Private DNS Resolver. Force-new.

    NOTE THE PROVIDER'S DOCUMENTATION IS WRONG ABOUT THIS FIELD. It reads "Specifies the ID of the
    Private DNS Resolver Outbound Endpoint" - a copy-paste error. The value is the ID of the
    RESOLVER, not of the endpoint. The same error appears on the inbound endpoint's documentation.
    The provider validates it as a resolver ID, which is what settles it.

    The endpoint's own Resource ID is built from this one plus the endpoint name, which is why
    changing this replaces the endpoint.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.private_dns_resolver_id)) > 0
    error_message = "private_dns_resolver_id must not be empty or whitespace."
  }

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Network/dnsResolvers/[^/]+$", trimspace(var.private_dns_resolver_id)))
    error_message = "private_dns_resolver_id must be a full Private DNS Resolver Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Network/dnsResolvers/<name>. The check is anchored deliberately: an outbound endpoint ID extends this same path with /outboundEndpoints/<name>, so an unanchored pattern would accept the child where the parent is wanted."
  }
}

variable "subnet_id" {
  description = <<-EOT
    Resource ID of the subnet the endpoint attaches to. Force-new.

    A FLAT ARGUMENT, unlike the inbound endpoint. That sibling carries its subnet inside a required
    ip_configurations block alongside an IP address and an allocation method; this resource takes the
    subnet directly and has no IP configuration at all, because an outbound endpoint is not
    provisioned with an address of its own - it is an egress path, not a listener. The two endpoints
    are the same kind of object in Azure's portal and a different shape in Terraform.

    The subnet must be dedicated: Azure forbids two DNS resolver endpoints sharing one, so an inbound
    and an outbound endpoint on the same resolver need two separate subnets.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.subnet_id)) > 0
    error_message = "subnet_id must not be empty or whitespace."
  }

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Network/virtualNetworks/[^/]+/subnets/[^/]+$", trimspace(var.subnet_id)))
    error_message = "subnet_id must be a full subnet Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Network/virtualNetworks/<vnet>/subnets/<subnet>. Anchored deliberately, so neither a virtual network ID nor a resolver ID is accepted where a subnet ID is wanted."
  }
}

variable "location" {
  description = <<-EOT
    Azure region for the endpoint. Force-new.

    MUST MATCH THE PARENT RESOLVER'S REGION. Azure requires a resolver to reference a virtual network
    in the resolver's own region, and the endpoint's subnet must be inside that virtual network - so
    all three are effectively one region. This module CANNOT check the match: a resolver's Resource ID
    carries its subscription, resource group and name, and not its region. The constraint is stated
    rather than approximated.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must not be empty or whitespace."
  }

  validation {
    condition     = can(regex("^[a-z0-9]+$", trimspace(lower(var.location))))
    error_message = "location must be an Azure region short name such as \"eastus2\" or \"westus2\", with no spaces or punctuation. A display name like \"East US 2\" is rejected."
  }
}

variable "tags" {
  description = <<-EOT
    Tags applied to the endpoint.

    THE ONLY UPDATABLE FIELD ON THIS RESOURCE. name, the resolver reference, subnet_id and location
    are all force-new, and the provider's update path touches nothing but tags. See
    tags_are_the_only_field_that_updates_in_place.
  EOT
  type        = map(string)
  default     = {}
}

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts. All four operations are supported.

    The update timeout governs a tag change and nothing else, because tags are the only field that
    updates in place. The DELETE timeout is the one worth raising: an outbound endpoint cannot be
    deleted until every forwarding ruleset attached to it, and every virtual-network link under those
    rulesets, has been deleted first.

    Object-type conversion silently discards keys that are not declared here, so a misspelled key is
    dropped without an error.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null ? true : alltrue([
      for v in compact([
        try(var.timeouts.create, null),
        try(var.timeouts.read, null),
        try(var.timeouts.update, null),
        try(var.timeouts.delete, null),
      ]) : can(regex("^[0-9]+([.][0-9]+)?(s|m|h)$", v))
    ])
    error_message = "Each timeouts value must be a Go duration such as \"30m\", \"5m\" or \"1h\". Values like \"30 minutes\" are rejected."
  }
}
