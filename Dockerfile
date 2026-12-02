# syntax=docker/dockerfile:1.7

ARG R_VERSION=4.6.1
ARG UTF8_LOCALE=en_US.UTF-8
ARG GENERATE_RUNTIME_LOCK=0
ARG RUNTIME_SOURCE_REVISION=""
ARG DHI_BASE=dhi.io/debian-base
ARG DHI_BUILD_TAG=trixie-dev
ARG DHI_RUNTIME_TAG=trixie

FROM ${DHI_BASE}:${DHI_BUILD_TAG} AS builder

ARG R_VERSION
ARG UTF8_LOCALE
ARG GENERATE_RUNTIME_LOCK
ARG DATAQUIER_VERSION=""
ARG DATAQUIER_REPOS="https://packages.qihs.uni-greifswald.de/repository/ship-snapshot-r/,https://cloud.r-project.org/"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=${UTF8_LOCALE} \
    LC_ALL=${UTF8_LOCALE} \
    R_REMOTES_NO_ERRORS_FROM_WARNINGS=true \
    R_KEEP_PKG_SOURCE=no \
    DATAQUIER_INSTALL_LIB=/opt/R/${R_VERSION}/lib/R/site-library \
    R_LIBS_SITE=/opt/R/${R_VERSION}/lib/R/site-library \
    PATH=/opt/R/${R_VERSION}/bin:/usr/local/bin:/usr/bin:/bin

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      file \
      findutils \
      gawk \
      gzip \
      locales \
      tar \
      xz-utils \
      cmake \
      cargo \
      gfortran \
      make \
      pandoc \
      rustc \
      libcairo2-dev \
      libcurl4-openssl-dev \
      libfontconfig1-dev \
      libfreetype6-dev \
      libfribidi-dev \
      libharfbuzz-dev \
      libicu-dev \
      libjpeg-dev \
      libgit2-dev \
      libmariadb-dev \
      libnode-dev \
      libpng-dev \
      libpq-dev \
      librsvg2-dev \
      libsodium-dev \
      libssh2-1-dev \
      libssl-dev \
      libtiff-dev \
      libudunits2-dev \
      libuv1-dev \
      libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

RUN localedef --no-archive -i en_US -f UTF-8 en_US.UTF-8

RUN curl -Ls "https://github.com/r-lib/rig/releases/download/latest/rig-linux-$(arch)-latest.tar.gz" \
      | tar xz -C /usr/local \
    && RIG_PLATFORM=debian-13 rig add "${R_VERSION}" \
    && rig default "${R_VERSION}" \
    && mkdir -p "${R_LIBS_SITE}" \
    && R --version

COPY scripts/runtime-packages.R \
     scripts/install-r-packages.R \
     scripts/create-runtime-lock.R \
     /usr/local/bin/
RUN Rscript --vanilla /usr/local/bin/install-r-packages.R

RUN if test -n "$DATAQUIER_VERSION"; then \
      Rscript --vanilla -e "repos <- strsplit(Sys.getenv('DATAQUIER_REPOS'), ',', fixed = TRUE)[[1]]; remotes::install_version('dataquieR', version = Sys.getenv('DATAQUIER_VERSION'), upgrade = 'never', dependencies = FALSE, repos = repos, lib = Sys.getenv('DATAQUIER_INSTALL_LIB'), INSTALL_opts = '--byte-compile')"; \
    else \
      Rscript --vanilla -e "repos <- strsplit(Sys.getenv('DATAQUIER_REPOS'), ',', fixed = TRUE)[[1]]; install.packages('dataquieR', repos = repos, dependencies = FALSE, lib = Sys.getenv('DATAQUIER_INSTALL_LIB'), INSTALL_opts = '--byte-compile')"; \
    fi

RUN if test "$GENERATE_RUNTIME_LOCK" = "1"; then \
      Rscript --vanilla -e "install.packages('renv', repos = 'https://cloud.r-project.org/', lib = Sys.getenv('DATAQUIER_INSTALL_LIB'))"; \
      mkdir -p /runtime-lock; \
      Rscript --vanilla /usr/local/bin/create-runtime-lock.R /runtime-lock/renv.lock; \
    fi

RUN find "/opt/R/${R_VERSION}/lib/R/site-library" -type d -name doc -prune -exec rm -rf {} + \
    && find "/opt/R/${R_VERSION}/lib/R/site-library" -type d -name tests -prune -exec rm -rf {} + \
    && find "/opt/R/${R_VERSION}/lib/R/site-library" -type f -name '*.so' -exec strip --strip-unneeded {} + || true

RUN Rscript --vanilla -e "library(dataquieR); invisible(tools::Rd_db('dataquieR')); library(shiny); library(DT); library(DT2); library(plotly); library(writexl); library(zip); cat(as.character(packageVersion('dataquieR')), '\n')"

COPY scripts/copy-linked-runtime-deps.sh /usr/local/bin/copy-linked-runtime-deps.sh
RUN mkdir -p \
      /dhi-rootfs/opt \
      /dhi-rootfs/usr/local/bin \
      /dhi-rootfs/usr/bin \
      /dhi-rootfs/usr/lib/locale \
      /dhi-rootfs/opt/dataquieRLauncher \
      /dhi-rootfs/home/dataquier \
      /dhi-rootfs/tmp/dataquier \
      /dhi-rootfs/data \
    && cp -a "/opt/R" /dhi-rootfs/opt/R \
    && cp -a /usr/local/bin/R /usr/local/bin/Rscript /dhi-rootfs/usr/local/bin/ \
    && cp -a \
      /usr/bin/pandoc \
      /usr/bin/sed \
      /usr/bin/grep \
      /dhi-rootfs/usr/bin/ \
    && cp -a /usr/lib/locale/en_US.utf8 /dhi-rootfs/usr/lib/locale/ \
    && copy-linked-runtime-deps.sh \
      /dhi-rootfs \
      "/opt/R/${R_VERSION}" \
      /usr/bin/pandoc \
      /usr/bin/sed \
      /usr/bin/grep \
    && chown -R 65532:65532 \
      /dhi-rootfs/opt/dataquieRLauncher \
      /dhi-rootfs/home/dataquier \
      /dhi-rootfs/tmp/dataquier \
      /dhi-rootfs/data

FROM scratch AS runtime-lock
COPY --from=builder /runtime-lock/renv.lock /renv.lock

FROM ${DHI_BASE}:${DHI_RUNTIME_TAG} AS runtime

ARG R_VERSION
ARG UTF8_LOCALE
ARG RUNTIME_SOURCE_REVISION

LABEL org.dataquier.runtime.source="https://gitlab.com/libreumg/dataquier-image" \
      org.dataquier.runtime.source-manifest-sha256="${RUNTIME_SOURCE_REVISION}"

COPY --from=builder /dhi-rootfs /
COPY --chown=65532:65532 app/dataquieRLauncher /opt/dataquieRLauncher
COPY Rprofile.site /opt/R/${R_VERSION}/lib/R/etc/Rprofile.site

ENV LANG=${UTF8_LOCALE} \
    LC_ALL=${UTF8_LOCALE} \
    HOME=/home/dataquier \
    TMPDIR=/tmp/dataquier \
    DATAQUIER_SESSION_ROOT=/opt/dataquieRLauncher/www/sessions \
    R_LIBS_SITE=/opt/R/${R_VERSION}/lib/R/site-library \
    TZ=UTC \
    PLATFORM=docker \
    PATH=/opt/R/${R_VERSION}/bin:/usr/local/bin:/usr/bin

RUN Rscript --vanilla -e "stopifnot(l10n_info()[['UTF-8']]); library(dataquieR); invisible(tools::Rd_db('dataquieR')); library(shiny); library(DT); library(DT2); library(plotly); library(writexl); library(zip); cat(as.character(packageVersion('dataquieR')), '\n')"

USER 65532:65532
WORKDIR /opt/dataquieRLauncher
EXPOSE 3838

CMD ["/usr/local/bin/R", "-e", "shiny::runApp('/opt/dataquieRLauncher', port=3838, host='0.0.0.0')"]
