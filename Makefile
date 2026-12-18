.PHONY: build run install test coverage-check lint ci release notarize

build:
	./script/build_and_run.sh --build-only

run:
	./script/build_and_run.sh

install:
	./script/build_and_run.sh --install

test:
	swift test --enable-code-coverage

coverage-check:
	python3 script/coverage.py

lint:
	bash -n script/build_and_run.sh
	shellcheck script/build_and_run.sh
	markdownlint README.md Assets/ICON.md
	actionlint

ci: lint test coverage-check build

release:
	BUILD_CONFIGURATION=release ./script/build_and_run.sh --build-only
	ditto -c -k --sequesterRsrc --keepParent dist/NetworkModes.app dist/NetworkModes-macos.zip

notarize:
	python3 script/notarize.py
