.PHONY: test lint
test:
	@bash tests/run.sh
lint:
	@shellcheck -x bin/snitchd lib/*.sh install.sh uninstall.sh scripts/*.sh
