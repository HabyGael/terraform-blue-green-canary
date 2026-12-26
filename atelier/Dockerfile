# L'atelier : Terraform, bash, curl, zip et le client Docker, les mêmes pour tout le monde (Windows, macOS, Linux).
# Construit par atelier.cmd ou atelier.sh (il faut Internet la première fois ; ensuite, c'est immédiat).
FROM hashicorp/terraform:1.13.3
RUN apk add --no-cache bash curl docker-cli nano unzip zip
ENV MOULIN_HOTE=host.docker.internal \
    PS1="\[\e[1;35m\]atelier\[\e[0m\]:\w$ "
WORKDIR /projet
ENTRYPOINT ["/bin/bash"]
