# Task 3: MySQL Read Replicas, RBAC, NetworkPolicy & Helm

## Implementer Details

| Field  | Details                                  |
| ------ | ---------------------------------------- |
| Name   | `<YOUR FULL NAME>`                       |
| GitHub | `<YOUR GITHUB USERNAME>`                 |
| Email  | `<YOUR EMAIL>`                           |
| Course | Kubernetes Course - MLOps MENA Community |
| Task   | Task Session 3                           |
| Date   | `<DATE>`                                 |

## Environment

| Item       | Value                                       |
| ---------- | ------------------------------------------- |
| Cloud      | AWS EC2 (us-east-1), m7i-flex.large, Ubuntu |
| Kubernetes | minikube (Docker driver), 3 nodes, Calico   |
| Ingress    | NGINX Ingress Controller (minikube addon)   |
| Tools      | Docker, kubectl, minikube, Helm, openssl    |

## Description

The Task 2 stack grows into a production-style setup:

- MySQL is split into `mysql-write` (1 replica, writes) and `mysql-read` (2 replicas, reads). The read servers copy every change from the write server with GTID replication.
- New images tagged `task3` (`webapp-api:task3`, `webapp-mysql:task3`). The app sends writes to `mysql-write` and reads to `mysql-read`, so it has a new ConfigMap.
- A cluster user `dev-user` (certificate, group `webapp-devs`) with rights only in `webapp-stack`, plus PersistentVolumes.
- A NetworkPolicy opens MySQL port 3306 only to the app and to the MySQL Pods.
- Everything is packaged as one Helm chart `webapp-stack` and installed by `dev-user` as release `webapp`.

```
dev-user --helm install--> webapp-stack chart
Browser -> Ingress -> Service webapp-api -> 2 app Pods
                         writes -> Service mysql-write -> 1 MySQL source Pod  (folder write/)
                         reads  -> Service mysql-read  -> 2 MySQL replica Pods (folders read/<pod-name>/)
                                       replicas copy from mysql-write
All MySQL Pods use PVC mysql-pvc -> PV mysql-pv (hostPath on minikube-m02)
NetworkPolicy mysql-allow-app: only app and MySQL Pods may reach port 3306
```

## Files

| File / folder         | Content                                                         |
| --------------------- | --------------------------------------------------------------- |
| `namespace.yaml`      | Namespace `webapp-stack`                                        |
| `create-user.sh`      | Creates the key, the CSR, approves it and saves the certificate |
| `csr.yaml`            | The CertificateSigningRequest for `dev-user`                    |
| `rbac.yaml`           | Role, RoleBinding, ClusterRole, ClusterRoleBinding              |
| `setup-kubeconfig.sh` | Adds cluster `k8s-lab`, user and context `dev-user@k8s-lab`     |
| `webapp-stack/`       | The Helm chart (`Chart.yaml`, `values.yaml`, `templates/`)      |

The private key `dev-user.key` and the certificate `dev-user.crt` are **not** uploaded.

## What I did

1. Created a fresh 3-node minikube cluster with Calico, enabled the Ingress controller, created the namespace `webapp-stack`.
2. Built `webapp-api:task3` and `webapp-mysql:task3` and loaded them into minikube.
3. Created `dev-user` with openssl and a CertificateSigningRequest, and approved it as admin.
4. Gave `dev-user` the Role `webapp-developer` (namespace `webapp-stack`) and the ClusterRole `pv-manager`.
5. Added `dev-user` to my kubeconfig with `kubectl config` and switched to the context `dev-user@k8s-lab`.
6. Wrote the Secret, ConfigMap, PV/PVC, `mysql-write`, `mysql-read`, `webapp-api`, NetworkPolicy and Ingress as chart templates.
7. Ran `helm lint` and `helm template`, then installed the chart as `dev-user`.
8. Verified rights, replication, the read/write split, the NetworkPolicy and a Helm upgrade and rollback.

## Screenshots

### 1. Cluster: 3 nodes Ready and Calico

![alt text](image-4.png)

### 2. task3 images loaded into minikube

![alt text](image-5.png)

### 3. Certificate request approved and issued

![alt text](image-6.png)

### 4. Role and bindings, and permission tests

![alt text](image-7.png)

### 5. kubeconfig context and `auth whoami`

![alt text](image-8.png)

### 6. `helm lint` and `helm template`

![alt text](image-9.png)

### 7. Pods running after `helm install`

![alt text](image-11.png)

### 8. `helm list` and `helm status`

![alt text](image-10.png)

### 9. Identity and rights (checks 1 to 3)

![alt text](image-12.png)

### 10. Objects (check 5)

![objects](images/10-objects.png)

### 11. Replicas and images (check 6)

![deployments](images/11-deployments.png)

### 12. Data folders on `minikube-m02` (check 7)

![folders](images/12-folders.png)

### 13. Replication and read-only replica (checks 8 and 9)

![replication](images/13-replication.png)

### 14. App configuration and `/api/info` (checks 10 and 11)

![config](images/14-config-info.png)

### 15. Write and read through the Ingress (check 12)

![write-read](images/15-write-read.png)

### 16. NetworkPolicy: app connects, other Pod times out (checks 13 and 14)

![netpol](images/16-netpol.png)

### 17. Helm upgrade to 3 replicas (check 15)

![upgrade](images/17-upgrade.png)

## Design notes

- **`subPath` and `subPathExpr`:** the three MySQL Pods share one PVC, but two MySQL servers can never share a data folder. The write server mounts `write/`, and each read Pod mounts `read/<pod-name>/`.
- **`nodeAffinity` on the PV:** a `hostPath` folder exists on one node only, so all MySQL Pods must run on `minikube-m02`.
- **`role: write` in the `mysql-write` Service selector:** otherwise it would also send traffic to the read servers.
- **Replication:** the replica finds the source by the Service name `mysql-write`, and builds a unique server ID from its Pod IP.
- **NetworkPolicy:** two items under one `from:` mean OR: the app and the MySQL Pods are both allowed on TCP 3306. Everything else times out.
- **Helm:** values for replicas, images and sizes are in `values.yaml`, and the namespace comes from `{{ .Release.Namespace }}`.
- **Certificates cannot be revoked,** so the certificate for `dev-user` is short-lived (7 days). Access is cut by deleting the bindings.

## Result

| #   | Check               | Result                                                                    |
| --- | ------------------- | ------------------------------------------------------------------------- |
| 1   | Identity            | `dev-user`, group `webapp-devs`                                           |
| 2   | Rights inside       | `yes`, `yes`                                                              |
| 3   | No rights outside   | `get nodes` Forbidden                                                     |
| 4   | Release             | `webapp`, `deployed`                                                      |
| 5   | Objects             | 3 Deployments, 3 Services, PVC, Secret, ConfigMap, Ingress, NetworkPolicy |
| 6   | Replicas and images | `webapp-api 2/2`, `mysql-write 1/1`, `mysql-read 2/2`, tag `task3`        |
| 7   | Folders             | `read`, `write`, one folder per read Pod                                  |
| 8   | Replication         | `Replica_IO_Running: Yes`, `Replica_SQL_Running: Yes`                     |
| 9   | Read-only replica   | `ERROR 1290 ... --super-read-only`                                        |
| 10  | App config          | `MYSQL_WRITE_HOST`, `MYSQL_READ_HOST`, no `MYSQL_HOST`                    |
| 11  | App info            | version `task3`, write `read_only: 0`, read `read_only: 1`                |
| 12  | Write / read        | written to `mysql-write-...`, served by `mysql-read-...`                  |
| 13  | App reaches MySQL   | `connected`                                                               |
| 14  | Others blocked      | timeout                                                                   |
| 15  | Helm values         | `webapp-api 3/3` after upgrade; rollback to `2/2`                         |
