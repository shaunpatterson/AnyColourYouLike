# Commands are the same locally, in git hooks and in CI.
SWIFT_PATHS := Sources Tests Package.swift

.PHONY: setup format lint test coverage bench habits check

setup:
	brew bundle
	scripts/opengrep.sh install
	uv tool install habit-hooks==1.5.0 --with habit-hooks-generic==1.5.0
	npm install -g jscpd@4
	pre-commit install --hook-type pre-commit --hook-type pre-push

format:
	swift format format -i -r $(SWIFT_PATHS)

lint:
	swift format lint -r --strict $(SWIFT_PATHS)
	scripts/swiftlint.sh lint --strict --quiet
	scripts/opengrep.sh test
	scripts/opengrep.sh scan

test:
	scripts/swift-test.sh

coverage:
	scripts/coverage.sh

bench:
	swift run -c release anycolour-bench

habits:
	habit-hooks --branch origin/main

check: lint habits coverage
