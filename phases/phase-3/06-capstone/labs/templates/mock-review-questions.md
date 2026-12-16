# Mock review questions

<!-- Module 3.6, Lab 7. 30 minutes: the demo (5), a few minutes of follow-up, then about 20 minutes of questions.
     The reviewer picks about 8 (at least one per group), or picks at random. Answer without notes;
     note every weak answer, and what you'll study. Model answers: each module's Self-check. -->

## Accounts, Linux, networking (Phase 0)
1. Walk me through how AWS decides whether a request is allowed. Where does an explicit deny win?
2. Trace a request from a browser to your task: DNS, internet gateway, route table, security groups.
3. Why does a NAT Gateway cost money even when idle, and how did you avoid needing one?

## Build and CI (Phase 1)
4. How does your pipeline push to ECR without a stored AWS key?
5. What's in Terraform state, why isn't it in Git, and what would you do if it were lost?
6. How do you know exactly which code is running right now?

## Running it (Phase 2)
7. ECS task vs service vs task definition: what's each for?
8. Walk me through a release, from merge to users. Where does a person decide? How does a bad release roll back?
9. What's your SLO, why that number, and what's an error budget for?
10. An alarm emails you at 3 a.m. What do you do in the first 10 minutes?
11. What's drift, how do you find it, and how do you fix it properly?

## More environments, more safety (Phase 3)
12. How does a change reach staging and prod? Why promote a release, not a build?
13. Which scanner catches what? What does your pipeline still not catch?
14. Why page on burn rate rather than on a 5xx threshold?
15. When would you move this to Kubernetes? What would it cost?
16. What did your failure matrix show you didn't detect?
17. Your state file is deleted. Talk me through the next ten minutes.

## Judgement
18. What's the biggest trade-off in your design, and when would you revisit it?
19. What broke during the course, and how did you debug it?
20. What would you change at ten times the traffic?
