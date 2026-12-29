# Terraform

These rules add to [general.md](general.md).

Where [AWS](https://docs.aws.amazon.com/prescriptive-guidance/latest/terraform-aws-provider-best-practices/structure.html) and [Google](https://docs.cloud.google.com/docs/terraform/best-practices/general-style-structure) give naming guidance they agree, so one convention serves both clouds.

## Block labels

The label is the name Terraform code refers to: the second string of a `resource` or `data` block, and the only string of a `module`, `variable` or `output`.

- Write it in `snake_case`, as a singular noun.
- Name the role and leave the type to the address: `aws_db_instance.read_replica`, `google_compute_global_address.main`.
- Use `main` for the only resource of its type in a module. AWS also accepts `this`; keep whichever the module already uses.
- Tell siblings of one type apart by purpose: `primary` and `read_replica`.

## Variables, locals and outputs

- End a numeric name with its unit: `ram_size_gb`, `timeout_seconds`. For storage, Google asks for binary units: `disk_size_gib`.
- Name a boolean for the positive state: `enable_external_access`.

## Cloud-side names

The `name` argument is what the cloud console shows, and `snake_case` stops at the label. Use hyphens, within the service's own character and length limits:

```hcl
resource "google_compute_instance" "web_server" {
  name = "web-server"
}
```

Tags and labels follow the cloud: AWS's examples use `CostCenter`-style tag keys, and Google Cloud label keys must be lowercase.

## Modules and files

- Module repository: `terraform-<provider>-<name>`, as in `terraform-aws-ec2-instance`. The Terraform registry requires it.
- Nested module: `modules/<name>/`, named for what it provides (`log-archive`). When the best name is a resource type (`s3-bucket`), use the resource directly.
- Files: `main.tf`, `variables.tf`, `outputs.tf`, then a purpose for each further group: `network.tf`, `loadbalancer.tf`.

## Renaming

A rename can destroy infrastructure or break callers, so treat each kind separately:

- **Resource or module label**: add a `moved` block, or Terraform destroys the object and creates a new one.

  ```hcl
  moved {
    from = aws_db_instance.database_replica
    to   = aws_db_instance.read_replica
  }
  ```

- **Variable or output of a shared module**: this breaks every caller. Rename it only when the task calls for a breaking change.
- **`name` argument**: many resources are replaced when it changes. Keep the deployed name unless the user asked to change it.

## Check

1. In each folder you changed, run `tflint` with only its naming rule, which is off by default and enforces `snake_case` labels:

   ```bash
   tflint --only=terraform_naming_convention
   ```

2. Read each added name against the sections above. The linter can't see repeated types, plurals, missing units or negative booleans.
3. After a rename, run `terraform plan`. It passes when renamed objects show as moved, with none destroyed or replaced. Without credentials to plan, tell the user the rename is unverified.
