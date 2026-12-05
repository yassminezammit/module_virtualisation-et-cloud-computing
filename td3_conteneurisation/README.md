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
