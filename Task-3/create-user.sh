#!/usr/bin/env bash
# Step 3: create the certificate user dev-user (CN = user name, O = group).
# Run as ADMIN (context "minikube"). Never upload dev-user.key to GitHub.
set -euo pipefail
export MSYS_NO_PATHCONV=1          # needed only for Git Bash on Windows

kubectl config use-context minikube

openssl genrsa -out dev-user.key 2048
openssl req -new -key dev-user.key -out dev-user.csr -subj "/CN=dev-user/O=webapp-devs"

cat > csr.yaml <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: dev-user
spec:
  request: $(base64 < dev-user.csr | tr -d '\n')
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 604800        # 7 days: certificates cannot be revoked
  usages:
    - client auth
EOF

kubectl apply -f csr.yaml
kubectl certificate approve dev-user
sleep 3
kubectl get csr dev-user                                    # expect: Approved,Issued
kubectl get csr dev-user -o jsonpath='{.status.certificate}' | base64 -d > dev-user.crt
echo "Created dev-user.key, dev-user.csr, dev-user.crt"
