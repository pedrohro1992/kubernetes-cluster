FROM ghcr.io/actions/actions-runner:2.339.1@sha256:c42d2486c3e48af611257202bf1616cceaa916d5b56d5a1c84a5a138d206e84f
USER root
WORKDIR /tmp
RUN set -eu; \
    curl -fsSL --retry 3 https://releases.hashicorp.com/terraform/1.17.2/terraform_1.17.2_linux_amd64.zip -o terraform.zip; \
    echo 'e6f16b2f0b137ee5729caa8c4e79a3bae4ee261acd198a1fcfa8584a6296605b  terraform.zip' | sha256sum -c -; \
    unzip terraform.zip terraform -d /usr/local/bin; \
    curl -fsSL --retry 3 https://dl.k8s.io/release/v1.35.12/bin/linux/amd64/kubectl -o kubectl; \
    echo '8f92535a14b567adbda5b48f8192105ad42f53027d9b5f9edb869451809917e6  kubectl' | sha256sum -c -; \
    install kubectl /usr/local/bin; \
    curl -fsSL --retry 3 https://get.helm.sh/helm-v3.22.2-linux-amd64.tar.gz -o helm.tar.gz; \
    echo 'ceb5ab7ba9f8e973a79c23fe68b5932dbf4f943cb2de0679aaf54e68794a9ffd  helm.tar.gz' | sha256sum -c -; \
    tar xzf helm.tar.gz --strip-components=1 -C /usr/local/bin linux-amd64/helm; \
    rm terraform.zip kubectl helm.tar.gz

# Match the WSL state directory owner without inheriting sudo or docker groups.
ARG HOST_UID=1000
RUN install -d -o "$HOST_UID" -g 1001 -m 0700 /registration && \
    chown "$HOST_UID":1001 /home/runner && chmod 0750 /home/runner
COPY --chmod=755 *.sh /usr/local/bin/
ENV HOME=/home/runner ACTIONS_RUNNER_HOOK_JOB_COMPLETED=/usr/local/bin/cleanup.sh
WORKDIR /home/runner
USER ${HOST_UID}:1001
ENTRYPOINT ["/usr/local/bin/start.sh"]
