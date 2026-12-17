package ia462.docker

import rego.v1

# This project uses ordinary, single-line FROM and USER instructions.
# A HEALTHCHECK may continue on the next line.
lines := [lower(trim_space(line)) | some line in input]
froms := [i | some i, line in lines; regex.match("^from[[:space:]]+", line)]
runtime := max(froms)
users := [i | some i, line in lines; i > runtime; regex.match("^user[[:space:]]+", line)]

deny contains "Expected separate builder and runtime stages" if count(froms) < 2

deny contains sprintf("Line %d needs a base image pinned to a SHA-256 digest", [i + 1]) if {
	some i in froms
	not regex.match("^from[[:space:]]+[^[:space:]]+@sha256:[a-f0-9]{64}([[:space:]]+as[[:space:]]+[-a-z0-9_.]+)?$", lines[i])
}

deny contains "The final stage needs an explicit USER" if count(users) == 0

deny contains "The final USER must be appuser or UID 10001" if {
	count(users) > 0
	not regex.match("^user[[:space:]]+(appuser|10001)(:(appgroup|10001))?$", lines[max(users)])
}

has_healthcheck if {
	some i, line in lines
	i > runtime
	regex.match("^healthcheck[[:space:]]+.*cmd[[:space:]]+", line)
}

# The CMD portion of this project's HEALTHCHECK follows a line continuation.
has_healthcheck if {
	some i, line in lines
	i > runtime
	regex.match("^healthcheck[[:space:]]+", line)
	endswith(line, "\\")
	regex.match("^cmd[[:space:]]+", lines[i + 1])
}

deny contains "The final stage requires a health check" if not has_healthcheck

deny contains "HEALTHCHECK NONE disables monitoring" if {
	some i, line in lines
	i > runtime
	regex.match("^healthcheck[[:space:]]+none", line)
}

deny contains "Use COPY in place of ADD" if {
	some line in lines
	regex.match("^add[[:space:]]+", line)
}

default allow := false

allow if {
	is_array(input)
	count(deny) == 0
}
