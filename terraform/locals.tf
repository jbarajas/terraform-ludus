locals {
  normalized_name = replace(lower(var.name_prefix), "_", "-")
  resource_group  = coalesce(var.resource_group_name, "rg-${local.normalized_name}")

  common_tags = merge(
    {
      project    = var.project_name
      lab        = "ludus"
      managed_by = "terraform"
    },
    var.tags
  )
}
