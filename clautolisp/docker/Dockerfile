# The base follows the platform the image is built for: amd64 by default,
# arm64 for build:clautolisp-ci-image:arm64:* (kaniko --custom-platform).
# CCL publishes no Linux arm64 build, so the arm64 image has no ccl
# (arm64-ci-image-runs-x86-64-ccl); the amd64 image is unchanged.
FROM debian:bookworm-slim

ARG DEBIAN_FRONTEND=noninteractive
ARG CCL_VERSION=1.13
ARG QUICKLISP_URL=https://beta.quicklisp.org/quicklisp.lisp

ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8
ENV HOME=/root
ENV XDG_CACHE_HOME=/root/.cache

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bzip2 \
      ca-certificates \
      cmake \
      curl \
      emacs-nox \
      fonts-dejavu-core \
      g++ \
      gcc \
      git \
      graphviz \
      libc6-dev \
      make \
      m4 \
      python3-yaml \
      qt6-base-dev \
      sbcl \
      tar \
      texinfo \
      texlive \
      texlive-latex-extra \
      texlive-plain-generic \
      texlive-xetex \
      xz-utils \
      zip \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /opt

RUN if [ "$(dpkg --print-architecture)" != amd64 ]; then \
      echo "no CCL for $(dpkg --print-architecture): CCL ${CCL_VERSION} has no Linux build for it"; \
      exit 0; \
    fi \
 && git clone --depth 1 --branch "v${CCL_VERSION}" https://github.com/Clozure/ccl.git ccl \
 && curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors --connect-timeout 30 -4 \
      -o /tmp/linuxx86.tar.gz \
      "https://github.com/Clozure/ccl/releases/download/v${CCL_VERSION}/linuxx86.tar.gz" \
 && tar -xzf /tmp/linuxx86.tar.gz -C /opt/ccl \
 && printf '%s\n' '#!/bin/sh' 'exec /opt/ccl/lx86cl64 "$@"' > /usr/local/bin/ccl \
 && chmod +x /usr/local/bin/ccl \
 && rm -f /tmp/linuxx86.tar.gz

RUN mkdir -p /root/.cache /root/quicklisp /tmp/quicklisp

RUN curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors --connect-timeout 30 -4 \
      -o /tmp/quicklisp.lisp "${QUICKLISP_URL}" \
 && sbcl --noinform --no-userinit --non-interactive \
      --load /tmp/quicklisp.lisp \
      --eval '(quicklisp-quickstart:install :path #P"/root/quicklisp/")' \
      --eval '(sb-ext:quit)' \
 && sbcl --noinform --no-userinit --non-interactive \
      --eval '(load #P"/root/quicklisp/setup.lisp")' \
      --eval '(ql:quickload (list "fiveam" "bordeaux-threads" "trivial-gray-streams" "babel" "cl-ppcre" "alexandria" "cffi" "usocket") :silent t)' \
      --eval '(sb-ext:quit)' \
 && if command -v ccl >/dev/null; then \
      ccl --no-init --quiet \
        --eval '(load #P"/root/quicklisp/setup.lisp")' \
        --eval '(ql:quickload (list "fiveam" "bordeaux-threads" "trivial-gray-streams" "babel" "cl-ppcre" "alexandria" "cffi" "usocket") :silent t)' \
        --eval '(ccl:quit)'; \
    fi \
 && rm -f /tmp/quicklisp.lisp

WORKDIR /workspace
