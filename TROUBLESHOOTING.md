# Troubleshooting and Incident Analysis

Four issues encountered during implementation, followed by two controlled recovery experiments. These are lab incidents, not production outages.

## INC-001 — AWS Free Tier instance restriction

- **Symptom:** EC2 provisioning failed when Terraform attempted to launch `t3.medium`.
- **Cause:** The instance type was not eligible under the account's Free Tier restrictions.
- **Diagnosis:** Checked instance eligibility using AWS CLI; Terraform state retained the previously created infrastructure.
- **Resolution:** Selected the eligible `m7i-flex.large` instance and removed the burstable CPU credit configuration.
- **Prevention:** Validate account-specific instance eligibility and applicable costs before deployment.
- **Outcome:** Instance type restriction resolved; a separate AZ compatibility error was encountered next.

## INC-002 — Availability Zone incompatibility

- **Symptom:** EC2 launch failed in `us-east-1e` with the selected instance type.
- **Cause:** The selected instance type was not offered in that Availability Zone.
- **Diagnosis:** Queried EC2 instance type offerings using AWS CLI.
- **Resolution:** Explicitly configured `us-east-1a` for the subnet in Terraform, reviewed the replacement plan and reapplied.
- **Prevention:** Check instance offerings before selecting an AZ; review resource replacements carefully.
- **Outcome:** EC2 provisioning succeeded.

## INC-003 — GitHub private email push rejection

- **Symptom:** GitHub rejected the initial push with `GH007`.
- **Cause:** Commit author email conflicted with GitHub email privacy settings.
- **Resolution:** Configured the GitHub-provided noreply email for this repository, amended the initial commit with the corrected author and pushed again.
- **Prevention:** Configure repository-specific Git identity before committing to a public repository.
- **Outcome:** Repository push succeeded without publishing the private email.

## INC-004 — Kubernetes Service selector mismatch

- **Symptom:** Argo CD showed Healthy and Synced and two Nginx pods were Running, but Service port forwarding timed out.
- **Impact:** Application could not be accessed through the intended Service.
- **Diagnosis:**

```bash
sudo kubectl get deployments
sudo kubectl get pods -o wide
sudo kubectl get pods --show-labels
sudo kubectl describe svc cloudops-service
sudo kubectl get endpointslices -l kubernetes.io/service-name=cloudops-service
```

- **Root cause:** The Service selected `app=cloudops-web`, while the pods were labeled `app=nginx`. The Service therefore had no matching endpoints.
- **Resolution:** Corrected `kubernetes/service.yaml` to use `app: nginx`, committed and pushed the fix (`b7833c8`), and allowed automated Argo CD synchronization to apply it. Earlier checks still showed the old configuration; subsequent controller logs confirmed successful sync of the new revision.
- **Verification:** The live Service reported two endpoints, the Deployment remained unchanged during the corrective sync, and the Nginx welcome page was successfully accessed through port forwarding and an SSH tunnel.
- **Prevention:** Validate labels and selectors together, verify deployed Git revisions, and use application smoke tests rather than relying solely on sync and resource health status.

![Missing endpoints](screenshots/04-service-connectivity-issue.png)

![Application recovery](screenshots/05-nginx-application.png)

## Controlled experiment 1 — Kubernetes workload recovery

- **Baseline:** Two ready Nginx pods.
- **Action:** Deleted one pod without modifying the Deployment or Git.
- **Observed result:** Kubernetes created a replacement pod and returned to two ready replicas.
- **Conclusion:** Kubernetes workload reconciliation restored the desired replica count.

![Pod recovery](screenshots/06-kubernetes-self-healing.png)

## Controlled experiment 2 — Argo CD configuration drift recovery

- **Baseline:** Git and live Deployment both specified two replicas.
- **Action:** Ran `sudo kubectl scale deployment nginx --replicas=4` without changing Git.
- **Observed result:** Live desired replicas changed to four, then automatically returned to two. The Deployment settled at two ready, up-to-date and available replicas.
- **Controller evidence:** Argo CD initiated an automated sync at the unchanged revision `b7833c8`, recorded a successful partial sync, and returned the application to Synced and Healthy.
- **Conclusion:** Argo CD self-healing corrected live configuration drift; Kubernetes reconciled the resulting workload state.

![Replica recovery](screenshots/07-argocd-self-healing.png)

![Controller events](screenshots/08-argocd-recovery-events.png)

## Operational lessons

Infrastructure availability, resource health, configuration synchronization and application accessibility are separate checks. GitOps automates delivery of declared configuration but does not guarantee that the configuration is logically correct. Diagnose the failing layer, correct the source of truth, and verify the recovery independently.
