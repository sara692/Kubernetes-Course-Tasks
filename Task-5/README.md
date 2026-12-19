# Task 5: Health Checks, Zero-Downtime Releases & GitOps with Argo CD

## Implementer
| | |
|---|---|
| Name | Sara Ibrahim Mohamed Omran |
| GitHub | [YOUR-GITHUB-USERNAME](https://github.com/sara692) |
| Email | saraomran433@gmail.com |
| Date | 19 12 2026 |

## GitOps repository
**https://github.com/YOUR-GITHUB-USERNAME/webapp-gitops**

## Environment
- AWS EC2 `m7i-flex.large` (us-east-1), Ubuntu, minikube (Docker driver), 3 nodes, Calico CNI, ingress-nginx
- Images: `webapp-api:task5`, `webapp-mysql:task3`
- Argo CD installed with Helm, chart version `ARGOCD-CHART-VERSION`, namespace `argocd`

## What changed in the chart (`changed-files/`)
| File | Change |
|---|---|
| `templates/webapp-api.yaml` | startup (`/health`), liveness (`/health`), readiness (`{{ .Values.app.readinessPath }}`) probes; RollingUpdate `maxSurge 1` / `maxUnavailable 0`; `terminationGracePeriodSeconds: 30`; `preStop: sleep 5`; `APP_VERSION` env from the image tag |
| `templates/mysql-write.yaml`, `mysql-read.yaml` | exec startup / liveness / readiness probes (`mysqladmin ping`, `SELECT 1`) |
| `templates/pdb.yaml` | PodDisruptionBudget `webapp-api`, `minAvailable: 1` |
| `values.yaml` | `app.readinessPath`, `app.pdb.minAvailable` |
| `dev-values.yaml` | copy of `webapp-gitops/environments/dev/values.yaml` (final state: `task5`, `/ready`) |
| `application.yaml` | Argo CD Application with automated sync, `prune` and `selfHeal` |

## Design notes
- **Liveness vs readiness:** liveness only checks the process (`/health`), so a slow database never restarts all app Pods. Readiness (`/ready`) checks both MySQL hosts, so a Pod with no database is removed from the Service instead of being restarted.
- **Startup probes** protect slow starts (app: 60 s, MySQL: 3 min) without loosening liveness.
- **Zero downtime:** `maxUnavailable: 0` + `maxSurge: 1` + the readiness gate means a new Pod must be ready before an old one is removed; `preStop sleep 5` lets the ingress controller drop the old Pod's endpoint before it shuts down.
- **PDB:** `minAvailable: 1` makes `kubectl drain` wait instead of evicting the last ready Pod (voluntary disruptions only).
- **GitOps:** Git is the source of truth. Manual changes are reverted by `selfHeal`; rollback is a `git revert`. Argo CD renders the chart with `helm template`, so `helm list` is empty.

## Results
| # | Check | Result |
|---|---|---|
| 1 | Argo CD pods Running | ✅ |
| 2 | Application `webapp` Synced / Healthy | ✅ |
| 3 | `helm list -n webapp-stack` empty | ✅ |
| 4 | Readiness `/ready`, liveness `/health` | ✅ |
| 5 | MySQL has 3 exec probes | ✅ |
| 6 | RollingUpdate maxSurge 1 / maxUnavailable 0 | ✅ |
| 7 | preStop `["sleep","5"]` | ✅ |
| 8 | `/ready` returns `{"status":"ready"}` | ✅ |
| 9 | `/api/info` shows `task5` | ✅ |
| 10 | Zero downtime during release (no `FAILED`) | ✅ |
| 11 | Self-heal 5 to 2 replicas | ✅ |
| 12 | `git log` shows release and Revert commits | ✅ |
| 13 | PDB min available 1, allowed disruptions 1 | ✅ |
| 14 | All nodes Ready after drain | ✅ |
| 15 | Task 3 messages still present | ✅ |

## Screenshots

All images are in the `images/` folder.

### Argo CD UI: `webapp` is Synced and Healthy (Screenshot 11)
![Screenshot 11](images/Screenshot%2011.png)

### Zero-downtime release: loop with no `FAILED` line (Screenshot 9)
![Screenshot 9](images/Screenshot%209.png)

### Zero-downtime release: Pods rolling one at a time (Screenshot 10)
![Screenshot 10](images/Screenshot%2010.png)

### Self-heal: 5 replicas reverted to 2 (Screenshot 12)
![Screenshot 12](images/Screenshot%2012.png)

### Rollback with `git revert` (Screenshot 13)
![Screenshot 13](images/Screenshot%2013.png)

### Node drain respecting the PDB (Screenshot 14)
![Screenshot 14](images/Screenshot%2014.png)

### Loop during the drain, still no `FAILED` (Screenshot 15)
![Screenshot 15](images/Screenshot%2015.png)

### Verification checks (Screenshots 16 to 19)
![Screenshot 16](images/Screenshot%2016.png)
![Screenshot 17](images/Screenshot%2017.png)
![Screenshot 18](images/Screenshot%2018.png)
![Screenshot 19](images/Screenshot%2019.png)

## Repository structure
```
Task-5/
├── README.md
├── changed-files/
│   ├── Chart.yaml
│   ├── values.yaml
│   ├── dev-values.yaml
│   ├── application.yaml
│   └── templates/ (webapp-api, mysql-write, mysql-read, pdb)
└── images/   (Screenshot 9.png ... Screenshot 19.png)
```
