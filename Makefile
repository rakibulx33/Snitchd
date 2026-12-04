.PHONY: test lint contributions
test:
	@bash tests/run.sh
lint:
	@shellcheck -x bin/snitchd lib/*.sh
contributions:
	@scripts/contributions.sh
