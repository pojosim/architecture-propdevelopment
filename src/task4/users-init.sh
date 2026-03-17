#!/bin/bash
# Скрипт для создания пользователей Kubernetes на основе сертификатов

# Проверка статуса Minikube
echo -e "Minikube статус: "
MINIKUBE_STATUS=$(minikube status --format='{{.Host}}' 2>/dev/null)
if [ "$MINIKUBE_STATUS" = "Running" ]; then
    echo "Running"
else
    echo "Для продолжения выполнения скрипта запустите: minikube start"
    exit 1
fi

mkdir -p ./certs || {
    echo "Не удалось создать директорию ./certs"
    exit 1
}

echo -e "\nСоздание namespace-ов"
kubectl get namespace development
kubectl get namespace testing

echo -e "\nТекущие namespace:"
kubectl get namespaces | grep -E "development|testing|default"

create_user() {
  USERNAME=$1
  GROUP=$2

  echo -e "\nСоздание пользователя $USERNAME..."

  echo -e "\nГенерация ключа для $USERNAME..."
  openssl genrsa -out "./certs/${USERNAME}.key" 2048
  if [ $? -ne 0 ]; then
       echo "Ошибка при создании ключа для $USERNAME"
       return 1
  fi

  cat > "./certs/${USERNAME}.conf" <<EOF
  [req]
  distinguished_name = req_distinguished_name
  prompt = no

  [req_distinguished_name]
  CN = ${USERNAME}
  O = ${GROUP}
EOF

  echo -e "\nГенерация CSR для $USERNAME..."
  openssl req -new -key "./certs/${USERNAME}.key" -out "./certs/${USERNAME}.csr" -config "./certs/${USERNAME}.conf"
     if [ $? -ne 0 ]; then
         echo "Ошибка при создании CSR для $USERNAME"
         return 1
     fi

  CSR_BASE64=$(cat ./certs/${USERNAME}.csr | base64 | tr -d '\n')

  kubectl config use-context minikube

  echo -e "\nСоздаем CSR конфиг в Kubernetes для $USERNAME..."
  cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ${USERNAME}
spec:
  request: ${CSR_BASE64}
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 31536000 # 1 year
  usages:
  - client auth
EOF

  if [ $? -ne 0 ]; then
      echo "Ошибка при создании CSR в Kubernetes для $USERNAME"
      return 1
  fi

  kubectl certificate approve ${USERNAME}

  kubectl get csr ${USERNAME} -o jsonpath='{.status.certificate}' | base64 --decode > ./certs/${USERNAME}.crt

  kubectl config set-credentials ${USERNAME} \
    --client-certificate=./certs/${USERNAME}.crt \
    --client-key=./certs/${USERNAME}.key \
    --embed-certs=true

  kubectl config set-context ${USERNAME}-context \
      --cluster=minikube \
      --user=${USERNAME}

  echo -e "\nПользователь $USERNAME создан. Сертификаты в ./certs/"
}

create_user "dev-dima" "developers"
create_user "viewer-anna" "viewers"

echo -e "\nПользователи в kubeconfig:"
kubectl config get-users

echo -e "\nКонтексты в kubeconfig:"
kubectl config get-context

echo -e "\nСоздание ролей в kubernetes:"
kubectl apply -f roles.yaml

echo -e "\nПривязка ролей к пользователям:"
kubectl apply -f roles-binding.yaml

echo -e "\nДля переключения на пользователя выполните:"
echo "  kubectl config use-context dev-dima-context"
echo "  kubectl config use-context viewer-anna-context"

echo ""
read -p "Инициализация пользователей завершена. Нажмите Enter для выхода..."