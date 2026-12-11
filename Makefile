QMLFORMAT ?= qmlformat

.PHONY: install uninstall check lint test

install:
	./install.sh

uninstall:
	./uninstall.sh

check: lint test

lint:
	shellcheck omarchy-pomodoro install.sh uninstall.sh tests/*.sh
	python3 -m json.tool manifest.json >/dev/null
	@if command -v "$(QMLFORMAT)" >/dev/null; then \
		"$(QMLFORMAT)" Pomodoro.qml >/dev/null && echo 'PASS: QML parses'; \
	else \
		echo 'SKIP: Qt 6 qmlformat not found'; \
	fi

test:
	bash tests/core.sh
	bash tests/integration.sh
