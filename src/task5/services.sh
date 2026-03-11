kubectl config use-context minikube

echo -e "\nСоздание подов..."
kubectl run front-end-app --image=nginx:alpine --labels role=front-end --expose --port 80
kubectl run back-end-api-app --image=nginx:alpine --labels role=back-end-api --expose --port 80
kubectl run admin-front-end-app --image=nginx:alpine --labels role=admin-front-end --expose --port 80
kubectl run admin-back-end-api-app --image=nginx:alpine --labels role=admin-back-end-api --expose --port 80

echo -e "\nОжидание запуска подов..."
sleep 10

echo -e "\nЗапущенные поды"
kubectl get pods

echo -e "\nПрименение сетевых политик..."
kubectl apply -f default-deny.yaml
kubectl apply -f non-admin-api-allow.yaml
kubectl apply -f admin-api-allow.yaml

echo ""
read -p "Инициализация серивосв и политик завершена. Нажмите Enter для выхода..."