# Self-check answers · 1.5 CI publishes images to ECR via OIDC

> Not linked from the module.

**1. OIDC role vs stored key.** (a) **Lifetime:** OIDC credentials expire within an hour; a key never expires until someone deletes it. (b) **Nothing stored:** there's no secret to leak from GitHub, a log or a laptop; the role ARN isn't a credential. (c) **Where it works from:** a stolen key works from anywhere; the role can only be assumed with a fresh token from *your* repo's `main` branch, signed by GitHub. Also: no rotation to remember, and the trust policy documents exactly who has access.

**2. `aud` and `sub`.** `aud = sts.amazonaws.com` makes sure the token was issued *for AWS*, not a token meant for some other service being replayed at STS. `sub` makes sure it came from *this* repository and branch: without it, a workflow in **any** GitHub repository could get a token GitHub signs and assume your role.

**3. `@<number>` in the subject.** Repositories created after 15 July 2026 use GitHub's **immutable** subject format, which adds the owner's and the repository's permanent numeric IDs, so a recreated or renamed repo with the same name can't impersonate it. If the trust policy uses the old `repo:OWNER/REPO:…` format, the strings don't match and every `AssumeRoleWithWebIdentity` fails with `Not authorized` (the debugging lab).

**4. Pull requests.** (a) The `publish` job's `if:` only runs on a `push` to `main`, so on a PR it's skipped and never asks for a token. (b) Even if a PR job did ask (say someone edited the workflow in their PR), its token's subject ends `:pull_request`, not `:ref:refs/heads/main`, so the trust policy refuses it. The second is the real security boundary; the first only saves minutes.

**5. `GetAuthorizationToken` on `*`.** That action doesn't support resource-level permissions: it returns a login token for the registry as a whole, so IAM only accepts `*` for it. On its own it lets you log in but not push or pull anything. The actions that push (`BatchCheckLayerAvailability`, `BatchGetImage`, `InitiateLayerUpload`, `UploadLayerPart`, `CompleteLayerUpload`, `PutImage`) do support resources, so they're limited to this repository's ARN.

**6. `id-token: write`.** It allows the job to request an OIDC token from GitHub. It's on `publish` only so `test` and `image` (which run on every PR, with any code a PR brings) can't get one at all: least privilege for each job. Job-level `permissions` replace the workflow-level ones for that job, which is why it repeats `contents: read`.

**7. `sha-3f9c2a1b7d04`.** The tag is the first 12 characters of the commit that was built: `git show 3f9c2a1b7d04` (or `git log -1 3f9c2a1b7d04`) in the repo shows it, and `git checkout 3f9c2a1b7d04` gives you exactly that code.

**8. `Not authorized to perform sts:AssumeRoleWithWebIdentity`.** The **trust policy**: the job couldn't become the role at all. If the trust policy were fine and the **permissions** policy were wrong, the credentials step would succeed and the failure would come later, from ECR, as an `AccessDenied` saying the role is `not authorized to perform: ecr:…` on the repository.
