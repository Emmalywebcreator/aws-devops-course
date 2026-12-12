# Solution · 1.4 debugging lab: "Terraform wants to create something that already exists"

> Not linked from the module. Try it first.

## The cause

Terraform decides what to do by comparing three things: your `.tf` files, its **state**, and what AWS reports for the objects *listed in state*. With the state file gone, state is empty, so as far as Terraform knows it manages nothing. It doesn't search your account for look-alikes. So `plan` honestly says "2 to add", and `apply` asks AWS to **create** a repository called `aws-devops-platform`. AWS refuses: names are unique within an account and region, and that one is taken.

## Diagnosis path

```bash
terraform state list            # (no output): Terraform tracks nothing
aws ecr describe-repositories --repository-names aws-devops-platform \
  --query 'repositories[0].[repositoryName,createdAt]' --output text     # but the repository is right there
```

`state list` printing nothing while the real repository exists is the whole story: the link between `aws_ecr_repository.app` and the real repository was in the lost file.

## The fix: import blocks

Create `imports.tf` in `infra/bootstrap`:

```hcl
import {
  to = aws_ecr_repository.app
  id = "aws-devops-platform"
}

import {
  to = aws_ecr_lifecycle_policy.app
  id = "aws-devops-platform"
}
```

`to` is the resource address in your files; `id` is how the provider identifies the real object. For both ECR resources it's the repository name (each resource's "Import" section in the provider docs says so: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository#import).

```bash
terraform plan
```

**What it must say:** `# aws_ecr_repository.app will be imported`, the same for the lifecycle policy, and `Plan: 2 to import, 0 to add, 0 to change, 0 to destroy.`

**What it must not say:** any `to add`, `to destroy` or `must be replaced`. If it shows a change *as well as* the import (`1 to change`), the real object differs from your files (drift, Lab 4). That's fine to apply if the change is what your files intend, but read it first.

```bash
terraform apply            # Apply complete! Resources: 2 imported, 0 added, 0 changed, 0 destroyed.
terraform plan -detailed-exitcode >/dev/null; echo $?      # 0
rm imports.tf
```

The repository's `createdAt` is unchanged: nothing was recreated, so any images it held would have survived.

**Not fixes:**
- Copying the backup back works here, but only because you happened to keep one: the lab is practising the situation where it's really lost.
- Deleting the real repository (or `terraform apply` after renaming it) "works" by destroying the thing you wanted to keep, images included.
- `terraform import aws_ecr_repository.app aws-devops-platform` (the older command form) also works; `import` blocks are preferred because they're reviewed in a plan before anything changes, and can go through a pull request.

## Model explanation

The state file was gone, so `terraform state list` was empty and Terraform planned to create a repository that already existed (`RepositoryAlreadyExistsException` from `apply`); two `import` blocks, both with the repository name as ID, put the existing repository and lifecycle policy back into state, and the next plan showed no changes.
