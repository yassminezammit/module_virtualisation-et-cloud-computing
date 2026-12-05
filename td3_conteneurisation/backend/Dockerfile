FROM debian:latest
RUN apt-get update && apt-get install -y bash htop vim net-tools
ENV OWNER=Yassmine
CMD ["sleep", "3600"]
RUN useradd nonroot
USER nonroot
