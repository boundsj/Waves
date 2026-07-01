WORKSPACE := Waves.xcworkspace
SCHEME := Waves
CONFIGURATION ?= Debug
# Default to macOS: the iOS 27 simulator runtime is not installed on this machine
# (only <= 26.5), and macOS builds + runs cleanly. Override for iOS, e.g.:
#   make build DESTINATION='generic/platform=iOS Simulator'
#   make test  DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro'
DESTINATION ?= platform=macOS
# Xcode used by `make open`. Beta and release Xcode share a bundle id, so open
# targets the app by path (-a) rather than by bundle id (-b). Override for release:
#   make open XCODE=/Applications/Xcode.app
XCODE ?= /Applications/Xcode-beta.app

.DEFAULT_GOAL := help
.PHONY: help install generate open edit clean build test

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

install: ## Resolve Tuist dependencies (no-op until external deps are added)
	tuist install

generate: ## Generate the Xcode project/workspace (without opening Xcode)
	tuist generate --no-open

open: ## Open the workspace in Xcode (generating it first if missing)
	@test -d $(WORKSPACE) || tuist generate --no-open
	open -a "$(XCODE)" $(WORKSPACE)

edit: ## Edit the Tuist manifests in a temporary Xcode project
	tuist edit

clean: ## Remove Tuist caches and generated project artifacts
	tuist clean
	rm -rf $(WORKSPACE) Waves.xcodeproj Derived

build: ## Build with xcodebuild (override DESTINATION / CONFIGURATION as needed)
	@test -d $(WORKSPACE) || tuist generate --no-open
	xcodebuild build -workspace $(WORKSPACE) -scheme $(SCHEME) -configuration $(CONFIGURATION) -destination '$(DESTINATION)'

test: ## Run unit tests with xcodebuild (override DESTINATION as needed)
	@test -d $(WORKSPACE) || tuist generate --no-open
	xcodebuild test -workspace $(WORKSPACE) -scheme $(SCHEME) -configuration $(CONFIGURATION) -destination '$(DESTINATION)'
