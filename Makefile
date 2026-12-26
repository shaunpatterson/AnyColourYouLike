# Commands are the same locally, in git hooks and in CI.
SWIFT_PATHS := Sources Tests App Package.swift

.PHONY: setup format lint test coverage mutate bench bench-check quiet fuzz ipad habits check run app e2e-ipad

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
	scripts/readme-images.sh

# The Mac build passes over whatever is only for iPadOS. This finds what does not compile there, without a simulator.
ipad:
	swift build --quiet --scratch-path .build/ipad --triple arm64-apple-ios26.0-simulator \
	  --sdk "$$(xcrun --sdk iphonesimulator --show-sdk-path)" --target AnyColourMac

test:
	scripts/swift-test.sh

coverage:
	scripts/coverage.sh

# Breaks FILE (one or more sources) in small ways and lists the breaks no test notices. SAMPLE limits how many,
# TESTS names the suites to use, and AGAIN=1 tries only what survived last time.
mutate:
	scripts/mutate.py $(FILE) --sample $(or $(SAMPLE),0) $(if $(TESTS),--tests '$(TESTS)') $(if $(AGAIN),--again)

bench:
	swift build -c release --product anycolour-bench
	. scripts/identity.sh && .build/release/anycolour-bench

# Made-up files, messages and work in child processes: every target for MINUTES in all, or only TARGET.
# SEED picks other cases. With TARGET, a SEED from a failure (its number, or the .case file) plays that case again.
fuzz:
	scripts/fuzz.sh

# How busy the app is when left alone, and for each stroke written. See docs/BATTERY.md.
quiet:
	swift build -c release --product anycolour-bench
	. scripts/identity.sh && .build/release/anycolour-bench quiet

# Fails if a step that used to cost the same on any board now grows with it.
bench-check:
	swift build -c release --product anycolour-bench
	. scripts/identity.sh && .build/release/anycolour-bench check

habits:
	habit-hooks --branch origin/main

check: lint ipad habits coverage

# The Mac app, for trying things without a simulator.
MAC_BUILD := .build/mac
run: app
	xcodebuild build -project App/AnyColour.xcodeproj -scheme AnyColourDesktop -configuration Release \
		-derivedDataPath $(MAC_BUILD) -quiet
	open "$(MAC_BUILD)/Build/Products/Release/Any Colour You Like.app"

app:
	xcodegen generate --spec App/project.yml

# Needs an accepted Xcode licence and an iOS simulator runtime.
e2e-ipad: app
	scripts/ipad-tests.sh
