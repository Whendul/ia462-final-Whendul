package ia462.docker_test

import data.ia462.docker
import rego.v1

base := "FROM python@sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
stages := [concat(" ", [base, "AS builder"]), concat(" ", [base, "AS runtime"])]
good := array.concat(stages, ["USER appuser", "HEALTHCHECK CMD python check.py"])

test_valid_build if docker.allow with input as good
test_root_override if not docker.allow with input as array.concat(good, ["USER 0"])
test_unpinned_base if not docker.allow with input as ["FROM python:latest", base, "USER appuser", "HEALTHCHECK CMD test"]
test_missing_runtime_user if not docker.allow with input as [base, "USER appuser", base, "HEALTHCHECK CMD test"]
test_disabled_check if not docker.allow with input as array.concat(good, ["HEALTHCHECK NONE"])
test_missing_healthcheck if not docker.allow with input as array.concat(stages, ["USER appuser"])
test_single_stage if not docker.allow with input as [base, "USER appuser", "HEALTHCHECK CMD test"]
test_add if not docker.allow with input as array.concat(good, ["ADD local /app/"])
