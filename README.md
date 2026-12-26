# Blue-green deployment with a canary release · Terraform + Docker

🇫🇷 [Version française](README.fr.md)

Final project for the course **420-N13-BB** (Collège de Bois-de-Boulogne, AEC Cloud Solutions Specialist, in partnership with AWS re/Start).

The client is the **Microbrasserie du Vieux-Moulin**, a fictional craft brewery with an online shop. The goal was to put new versions of the shop online **without downtime**. A new version is first released to a small share of customers (a canary). If something goes wrong, you can **roll back in under a minute**.

Everything runs locally in Docker and is managed with Terraform. No cloud account is needed. A table at the end maps each component to its AWS equivalent.

![Architecture](diagram.png)

## What the platform does

- **Blue-green deployment**: a Traefik load balancer sits in front of two Apache web servers, *blue* and *green*. The active color serves customers. The idle color receives the new version, which can be tested on a separate entry point (port 8090) before any customer sees it.
- **Canary by weight**: one variable, `poids_green` (0 to 100), sets the share of traffic sent to green. You go 10 % → 50 % → 100 % and observe at each step. Traefik reloads the new weights in about 2 seconds without restarting, so customers see no outage.
- **Rollback in under a minute**: set `poids_green` back to 0, then `plan` and `apply`. Only the small configuration container is replaced, and the servers are not touched.
- **Network isolation**: blue and green are only on an internal Docker network (`internal = true`) with no published ports. They can only be reached through the load balancer.
- **Two environments, one codebase**: `prod` and `test` are separate Terraform workspaces with their own state and their own `.tfvars` file. A precondition refuses to apply `test.tfvars` in the `prod` workspace, and the reverse.
- **Monitoring in production**: Prometheus scrapes the load balancer and drives a dashboard (visits per minute by color, 4xx/5xx errors, server health). An alarm fires when fewer than 2 servers have been healthy for 1 minute. Alertmanager then sends a FIRING email, followed by RESOLVED, to a local Mailpit inbox. Metrics are kept for 14 days.

| Setting | Production | Test | Why |
|---|---|---|---|
| `surveillance` | `true` (6 containers) | `false` (3 containers) | the test environment has no customers, so a failure there is not urgent |
| Ports | 8080 / 8090 / 9090 / 8025 | 8081 / 8091 | both environments can run at the same time |

## My part

The course provided a working starter kit: the `serveur` and `observabilite` modules, the workshop container (`atelier/`), the helper scripts and the web pages. My work was to complete it for this client, document it and test it:

- **Environment values** in `prod.tfvars` and `test.tfvars` (monitoring, ports, versions, weights).
- **Tags** on every container, network and volume (`Projet`, `Proprietaire`, `Environnement`), the Docker equivalent of AWS `default_tags`.
- **Instance-type guardrail**: a `validation` block that only allows `t3.micro` or `t3.small`.
- **`check` block**: after each apply, it confirms that the shop answers HTTP 200 and that the page contains the `moulin-ok` health marker (5 retries).
- **Alarm design**: threshold 2 and duration 1 minute. With threshold 2, the alarm fires as soon as *one* server goes down, for example green during a canary. One minute avoids false alarms while a container is replaced, and an email still arrives in about 1 min 30, well under the 5-minute requirement.
- **Dashboard panels**, 14-day metric retention and the `tableau_de_bord` output.
- **Deployment guide** ([DEPLOYMENT.fr.md](DEPLOYMENT.fr.md)): copy-paste commands, each with its expected output, written for a colleague who has never seen the code.
- **Runbook** ([RUNBOOK.md](RUNBOOK.md)): what the on-call person does when the alarm email arrives, including go/no-go criteria for a canary, known issues and the long-term fix.
- **Architecture diagram** drawn in draw.io ([diagram.fr.png](diagram.fr.png)).

## Results

- Production plan: **17 resources** (test: 13). The `check` block passes with no warning.
- At 10 %, `compter.sh 50` returned about 45 visits on blue and 5 on green. At 50 %, it was about 25 / 25.
- **Incident drills** on 16 and 29 November 2026. I made green fail during a 10 % canary: stopped with `docker stop` the first time, frozen with `docker pause` the second. Each time the alarm went to FIRING and the email arrived. Rolling back to 0 % removed every 503 within seconds, and the RESOLVED email arrived once green was repaired.
- Timeline of the 29 November drill: failure at 7:57 pm · FIRING around 7:59 · rollback around 8:02 · RESOLVED at 8:04.

## On AWS, this would be…

| Here (Docker) | On AWS |
|---|---|
| Traefik with weighted routing | Application Load Balancer, two target groups and a weighted `forward` listener (CodeDeploy blue-green) |
| blue and green containers | Two EC2 instances (t3.micro / t3.small) in a private subnet |
| Internal network with no ports | Private subnet and a security group that only accepts traffic from the ALB's security group |
| Workspaces with local state | Remote state in an S3 bucket, with locking |
| Prometheus alarm and dashboard | CloudWatch metrics (HealthyHostCount, 5xx), an alarm and a dashboard |
| Alertmanager and Mailpit | An SNS topic with an email subscription |
| `docker logs` | CloudWatch Logs with the CloudWatch agent |
| Docker labels | Tags through `default_tags` in the AWS provider |

## Run it

Prerequisite: Docker Desktop. All commands are typed in the workshop container, which already includes Terraform.

```bash
# Windows: double-click atelier.cmd  ·  macOS/Linux:
bash atelier.sh
bash preparer.sh                       # once: providers and images (< 1 GB)
terraform workspace new prod
terraform plan -var-file=prod.tfvars -out=plan.tfplan
terraform apply plan.tfplan            # shop: http://localhost:8080
bash compter.sh                        # 20 visits: which color and version answers
terraform plan -destroy -var-file=prod.tfvars -out=plan.tfplan && terraform apply plan.tfplan
```

The full procedure (canary, switch-over, rollback, teardown) is in [DEPLOYMENT.fr.md](DEPLOYMENT.fr.md).

## Repository structure

```
├── main.tf, variables.tf, check.tf, surveillance.tf, outputs.tf, versions.tf
├── prod.tfvars, test.tfvars        values for each environment
├── modules/serveur                 one web server (used for blue and green)
├── modules/observabilite           Prometheus, Alertmanager, Mailpit
├── pages/                          versions of the shop page
├── atelier/, atelier.cmd/.sh       workshop container (Terraform, bash, curl)
├── compter.sh, trafic.sh, inventaire.sh, preparer.sh
├── DEPLOYMENT.fr.md, RUNBOOK.md    guide and runbook (in French)
└── diagram.png, diagram.fr.png
```

The code, the guide and the runbook are in French, the language the course was taught in.

## Tech stack

Terraform (workspaces, modules, `check` blocks, `validation` and `precondition`) · Docker provider (kreuzwerker/docker) · Traefik v3 · Apache httpd · Prometheus · Alertmanager · Mailpit · Bash

## Credits

The starter kit (modules, workshop, scripts and pages) was provided by the course instructor and is published with permission.
