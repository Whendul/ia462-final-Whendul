FROM python:3.12-alpine3.24@sha256:c5ba3deef00c7758561a0f03c26f44f10589263d40e732b8748e0d1f38f6dd89 AS builder
COPY build.lock /tmp/build.lock
RUN python -m pip install --no-cache-dir --timeout 120 --require-hashes --only-binary=:all: -r /tmp/build.lock
WORKDIR /src
COPY source/ ./
# A git archive has no .git history for pbr to read.
ARG PBR_VERSION=1.9.4
RUN PBR_VERSION="$PBR_VERSION" python -m pip wheel --no-index --no-deps --no-build-isolation --wheel-dir /wheels .

FROM python:3.12-alpine3.24@sha256:c5ba3deef00c7758561a0f03c26f44f10589263d40e732b8748e0d1f38f6dd89 AS runtime
RUN apk upgrade --no-cache
COPY runtime.lock /tmp/runtime.lock
COPY --from=builder /wheels /wheels
RUN python -m pip install --no-cache-dir --timeout 120 --require-hashes --only-binary=:all: -r /tmp/runtime.lock \
    && python -m pip install --no-index --no-deps /wheels/bandit-1.9.4-py3-none-any.whl \
    && python -m pip check \
    && rm -rf /wheels
ENV PYTHONDONTWRITEBYTECODE=1 HOME=/tmp
USER 10001:10001
WORKDIR /tmp
RUN bandit --version
ENTRYPOINT ["bandit"]
CMD ["--version"]
