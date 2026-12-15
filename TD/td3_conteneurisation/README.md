# TD 3 — Conteneurisation

## 1. Frontend : un serveur web conteneurisé

Fichiers : `frontend/index.html` et `frontend/Dockerfile`.

```dockerfile
FROM nginx:latest
COPY index.html /usr/share/nginx/html/
EXPOSE 80
```

Construction et lancement :

```shell
docker build . -t mon-frontend
docker run -d -p 8080:80 --name frontend mon-frontend
```

`-p 8080:80` redirige le port 8080 de la machine vers le port 80 du conteneur. La page est visible sur http://localhost:8080.

**Quel est le point d'entrée de l'application ? Quelle commande s'exécute au démarrage du conteneur ?**

Le Dockerfile ne définit ni `CMD` ni `ENTRYPOINT` : ce sont ceux de l'image `nginx` qui sont utilisés. Le point d'entrée est le script `/docker-entrypoint.sh`, qui lance la commande `nginx -g "daemon off;"`. Le serveur nginx démarre donc au premier plan et sert la page sur le port 80.

**Que pouvez-vous observer après avoir modifié `index.html` ?**

La page affichée ne change pas tant qu'on ne reconstruit pas l'image. Le fichier `index.html` est copié dans l'image au moment du `docker build` : le conteneur en cours d'exécution utilise cette copie, pas le fichier de la machine. Pour voir la modification, il faut reconstruire l'image (`docker build`), supprimer l'ancien conteneur et en relancer un nouveau (`docker run`).

## 2. Backend : un conteneur de debug

Fichier : `backend/Dockerfile`.

```dockerfile
FROM debian:latest
RUN apt-get update && apt-get install -y bash htop vim net-tools
ENV OWNER=Yassmine
CMD ["sleep", "3600"]
RUN useradd nonroot
USER nonroot
```

`netstat` est fourni par le paquet `net-tools`. La commande `sleep 3600` garde le conteneur actif pendant une
 heure, car l'image Debian n'a pas de service qui tourne par défaut.

Construction et utilisation :

```shell
docker build . -t toolbox
docker run -d --name toolbox-ctn toolbox
docker exec -it toolbox-ctn /bin/bash
```

Dans le conteneur, `echo $OWNER` affiche `Yassmine`, et `htop` montre que le processus 1 est `sleep 3600`.

**Pourquoi n'avons-nous pas utilisé `EXPOSE` ?**

Ce conteneur ne fait tourner aucun service réseau : c'est seulement une boîte à outils dans laquelle on se connecte avec `docker exec`. Il n'écoute sur aucun port, il n'y a donc rien à exposer.

**Que constatez-vous avec `curl http://172.17.0.1:8080` ?**

Depuis le conteneur toolbox, la commande renvoie le code HTML de la page du frontend. `172.17.0.1` est l'adresse de la machine hôte sur l'interface `docker0`. Les conteneurs sont isolés les uns des autres, mais ils peuvent communiquer par le réseau Docker : la toolbox passe par l'hôte et le port 8080 redirigé pour joindre le frontend.

## 3. Gestion des droits utilisateur

Sans instruction `USER`, `whoami` affiche `root`, et l'installation de `curl` avec `apt-get install` fonctionne.

Après l'ajout de `RUN useradd nonroot` et `USER nonroot`, `whoami` affiche `nonroot`, et `apt install curl` échoue avec l'erreur `Permission denied` (`are you root?`).

**Qu'en déduisez-vous ?**

Par défaut, un conteneur s'exécute en root : tout processus du conteneur peut installer des paquets et modifier le système. En définissant un utilisateur sans privilèges avec `USER`, on applique le principe du moindre privilège. Si l'application est compromise, l'attaquant ne peut pas modifier le système du conteneur. Il est donc recommandé de ne pas exécuter les conteneurs en root.

## 4. Envoi de l'image sur Artifact Registry

```shell
gcloud auth activate-service-account student@polytech-dijon.iam.gserviceaccount.com --key-file="./student.json"
gcloud config set project polytech-dijon
gcloud auth configure-docker europe-west1-docker.pkg.dev

docker tag mon-frontend europe-west1-docker.pkg.dev/polytech-dijon/polytech-dijon/frontend-2026:yassmine-zammit
docker push europe-west1-docker.pkg.dev/polytech-dijon/polytech-dijon/frontend-2026:yassmine-zammit
```

Le tag contient l'adresse du registre (`europe-west1-docker.pkg.dev/polytech-dijon`), le nom du registre (`polytech-dijon`), puis le nom de l'image et sa version (`frontend-2026:yassmine-zammit`).

Résultat du push :

```
The push refers to repository [europe-west1-docker.pkg.dev/polytech-dijon/polytech-dijon/frontend-2026]
40748add9f4f: Layer already exists
2930fe57ac18: Layer already exists
96b93a1524c5: Layer already exists
81e1d16df76e: Pushed
9c2c223cd436: Layer already exists
0e963785aec6: Layer already exists
cf84a1d9ec18: Layer already exists
7863f34d5b18: Layer already exists
yassmine-zammit: digest: sha256:cfe616a28479df4ae7b6042064a74faec856188a18423a278847a998fa92d008 size: 2043
```

Une seule couche a été envoyée (`Pushed`) : celle qui contient `index.html`. Les autres couches, celles de l'image nginx, étaient déjà présentes dans le registre. Docker ne renvoie que les couches qui manquent.

Le fichier d'identifiants `student.json` n'est pas versionné : il est exclu par le `.gitignore`.














