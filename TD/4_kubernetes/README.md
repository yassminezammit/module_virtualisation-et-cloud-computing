# TD 4 — Kubernetes

Fichiers de ce dossier :

- `pod.yaml` : un Pod kuard simple
- `replicaset.yaml` : un ReplicaSet qui gère les Pods kuard
- `pod-liveness.yaml` : un Pod kuard avec une liveness probe et des requests/limits

Le fichier de connexion au cluster (`kubeconfig`) n'est pas versionné : il reste dans `~/.kube/config`.

## 1. Connexion au cluster et namespace

```shell
kubectl version --client
kubectl get namespace
kubectl create namespace yassmine
kubectl config set-context --current --namespace=yassmine
```

Toutes les commandes suivantes s'exécutent dans le namespace `yassmine`.

## 2. Pod

```shell
kubectl apply -f pod.yaml
kubectl get pod
kubectl describe pod kuard
kubectl port-forward kuard 8080:8080
```

L'application kuard est accessible sur http://localhost:8080. Elle indique `Serving on 10.1.1.100`, l'IP du Pod dans le cluster.

### Schéma : navigateur → Pod (port-forward)

```mermaid
flowchart LR
    A[Navigateur<br/>localhost:8080] --> B[kubectl port-forward<br/>sur mon PC]
    B -- tunnel via l'API du cluster --> C[API Server<br/>cluster GKE]
    C --> D[Pod kuard<br/>10.1.1.100]
    D --> E[Conteneur kuard<br/>port 8080]
```

Le Pod n'est pas exposé sur Internet. `kubectl port-forward` crée un tunnel temporaire entre le port 8080 de ma machine et le port 8080 du conteneur, en passant par l'API du cluster. C'est pour cela que kuard voit la requête arriver depuis `127.0.0.1`.

## 3. ReplicaSet

```shell
kubectl apply -f replicaset.yaml
kubectl get replicaset
kubectl get pod
kubectl delete pod kuard-rs-rvvrf
kubectl get pod
```

**Que pouvez-vous observer ?**

Après la suppression du Pod `kuard-rs-rvvrf`, un nouveau Pod `kuard-rs-psfwj` est recréé automatiquement en quelques secondes. Le ReplicaSet surveille en permanence le nombre de Pods qui portent ses labels (`app=frontend`, `soft=kuard`). Comme `replicas: 1`, il recrée un Pod dès qu'il en manque un. Le nouveau Pod a un nouveau nom et une nouvelle IP.

À l'inverse, le Pod `kuard` créé seul (partie 2) n'est géré par aucun contrôleur : s'il est supprimé, il n'est pas recréé.

## 4. Service

```shell
kubectl expose replicaset kuard-rs
kubectl get service
kubectl describe service kuard-rs
kubectl scale replicaset kuard-rs --replicas 3
kubectl get pod
kubectl port-forward svc/kuard-rs 8080:8080
```

Le Service `kuard-rs` est de type `ClusterIP`, avec l'IP fixe `10.2.12.151` et le port `8080`. Son sélecteur (`app=frontend,soft=kuard`) lui permet de retrouver tous les Pods du ReplicaSet, listés dans ses `Endpoints`.

### Schéma : navigateur → Service → Pods

```mermaid
flowchart LR
    A[Navigateur<br/>localhost:8080] --> B[kubectl port-forward<br/>sur mon PC]
    B -- tunnel --> S[Service kuard-rs<br/>ClusterIP 10.2.12.151:8080]
    S --> P1[Pod kuard-rs-psfwj]
    S --> P2[Pod kuard-rs-42d2w]
    S --> P3[Pod kuard-rs-5xrc2]
```

Le Service fournit une IP virtuelle stable et commune aux Pods. Les Pods sont jetables : ils peuvent être supprimés, redémarrer ou changer d'IP, mais on y accède toujours par la même adresse. Le nombre d'instances n'a pas d'importance pour le client. Avec `port-forward`, kubectl se connecte à l'un des Pods sélectionnés par le Service ; dans le cluster, le Service répartit le trafic entre les 3 Pods.

## 5. Liveness Probe

```shell
kubectl apply -f pod-liveness.yaml
kubectl get pods -w
kubectl port-forward kuard-liveness 8080:8080
```

Dans l'onglet *Liveness Probe* de kuard, la probe a été passée en échec (bouton *Fail*).

**Que se passe-t-il ?**

L'URL `/healthy` renvoie une erreur `500`. Kubernetes interroge la probe toutes les 10 secondes (`periodSeconds: 10`). Après 3 échecs consécutifs (`failureThreshold: 3`), il considère le conteneur comme défaillant : il le tue puis le redémarre automatiquement. Dans `kubectl get pods -w`, la colonne `RESTARTS` passe de 0 à 1. Après le redémarrage, kuard est de nouveau sain, la probe répond `200` et son historique repart à zéro.

```
kuard-liveness   1/1     Running   0             3s
kuard-liveness   1/1     Running   1 (1s ago)    72s
```

## 6. Requests & Limits

Bloc ajouté au conteneur de `pod-liveness.yaml` :

```yaml
resources:
  requests:
    cpu: "50m"
    memory: "128Mi"
  limits:
    cpu: "50m"
    memory: "128Mi"
```

**Quelle est la qualité de service (QoS) du pod ? Comment en être sûr ?**

La QoS est **Guaranteed**, car les requests sont égales aux limits, pour le CPU comme pour la mémoire. On le vérifie avec le champ `status.qosClass` du Pod :

```shell
kubectl get pod kuard-liveness -o jsonpath='{.status.qosClass}'
# Guaranteed
```

La même information apparaît dans `kubectl describe pod kuard-liveness`, à la ligne `QoS Class`.

Les trois classes possibles sont : `Guaranteed` (requests = limits), `Burstable` (requests inférieures aux limits) et `BestEffort` (aucune ressource définie, premier Pod évincé en cas de manque de ressources).

**Que constatez-vous en dépassant la limite de mémoire ?**

Dans l'onglet *Memory* de kuard, de la mémoire a été allouée jusqu'à dépasser 128 Mi.

- Dans kuard : l'application ne répond plus et la connexion du `port-forward` est coupée (`connection reset by peer`, puis `lost connection to pod`).
- Dans Kubernetes : le conteneur est tué par le système car il dépasse sa limite mémoire (`OOMKilled`, code de sortie 137), puis il est redémarré automatiquement.

```
NAME             READY   STATUS    RESTARTS      AGE
kuard-liveness   1/1     Running   1 (21m ago)   23m
    Last State:     Terminated
      Reason:       OOMKilled
      Exit Code:    137
```

Les limits empêchent donc une application de consommer plus de ressources que prévu et de pénaliser les autres Pods du cluster.
