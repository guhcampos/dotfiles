####################################################################################################
# GUHCAMPOS MAKEFILE
# -------------------------------------------------------------------------------------------------
# This Makefile is **purely** declarative. All imperative work **must** be deferred to `bash`
# scripts in the `scripts` directory.
####################################################################################################
SHELL := /bin/bash
OS := $(shell uname -s)

GUHCAMPOS_AGENT_SKILLS_REPO_URL ?= https://github.com/guhcampos/guhcampos-skills.git
GUHCAMPOS_AGENT_SKILLS_REPO_DIR ?= $(HOME)/.local/share/guhcampos-skills
GUHCAMPOS_AGENT_SKILLS_DIR ?= $(HOME)/.agents/skills
GUHCAMPOS_ANSIBLE := /opt/homebrew/bin/ansible-playbook
GUHCAMPOS_MAINTENANCE_BIN := $(HOME)/.local/bin/guhcampos-workstation-maintenance
GUHCAMPOS_MAINTENANCE_SCRIPT := $(CURDIR)/scripts/workstation-maintenance.bash
GUHCAMPOS_SANDBOX_CONTEXT_DIR ?=
GUHCAMPOS_SANDBOX_CONTEXT_ARGS = $(if $(SANDBOX_CONTEXT_DIR),-e "sandbox_context_dir=$(SANDBOX_CONTEXT_DIR)")
GUHCAMPOS_WORKSTATION_CONFIG ?=
GUHCAMPOS_TEST_DEBIAN_IMAGE := debian:bookworm-slim

####################################################################################################
# PUBLIC TARGETS
# -------------------------------------------------------------------------------------------------
# These are the targets a user should generally call. These are all PHONY and should not contain
# any recipes: they simply depend on private targets where the recipes actually reside.
####################################################################################################

.PHONY: basic
basic: ## bootstrap a new machine with basic settings: dotfiles and shell configuration
basic: _dotfiles

.PHONY: full
full: ## bootstrap a new machine and install managed applications
full: basic _maintenance-script $(if $(filter Darwin,$(OS)),_brew-install)

.PHONY: full-ai
full-ai: ## bootstrap a new machine, including AI configuration
full-ai: full ai

.PHONY: ai
ai: ## provision AI configuration: skills, `USER.md`, `AGENTS.md`, etc.
ai: _skills

.PHONY: brewfile
brewfile: ## update the contents of `Brewfile` with your current collection
brewfile: _brewfile

.PHONY: sandbox
sandbox: ## provision a specific sandbox: `make sandbox potato`
sandbox: _sandbox

.PHONY: sandboxes
sandboxes: ## provision all configured sandboxes with ansible
sandboxes: _sandboxes

.PHONY: test
test: ## executes tests in a docker container
test: _run_tests

.PHONY: help
help: ## show available targets
help: _show_help

.PHONY: help-full
help-full: ## show available targets - including private targets
help-full: _show_help_full

.DEFAULT_GOAL := basic

####################################################################################################
# PRIVATE TARGETS
# -------------------------------------------------------------------------------------------------
# These targets contain the actual recipes. All private targets should begin with `_` so they don't
# match the `_show_help` regex and are excluded from `make help`
####################################################################################################

.PHONY: _show_help
_show_help:
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z-]+:.*?## / {printf "  %-18s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.PHONY: _show_help_full
_show_help_full:
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  %-24s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.PHONY: _brewfile
_brewfile: Brewfile

.PHONY: Brewfile
Brewfile:
	brew bundle dump --force

.PHONY: _dotfiles
_dotfiles: ## link dotfiles into $HOME
	WORKSTATION_CONFIG='$(WORKSTATION_CONFIG)' ./scripts/link-dotfiles.bash

.PHONY: _maintenance-script
_maintenance-script: ## link maintenance script to $HOME/.local/bin
_maintenance-script: $(GUHCAMPOS_MAINTENANCE_BIN)

# link maintenance script to $HOME/.local/bin - allow custom script destination
$(GUHCAMPOS_MAINTENANCE_BIN): $(GUHCAMPOS_MAINTENANCE_SCRIPT)
	@GUHCAMPOS_MAINTENANCE_SCRIPT='$(GUHCAMPOS_MAINTENANCE_SCRIPT)' \
	GUHCAMPOS_MAINTENANCE_BIN='$(GUHCAMPOS_MAINTENANCE_BIN)' \
	bash  ./scripts/link-maintenance-script.bash

.PHONY: _skills
_skills: ## link agent skills into ~/.agents/skills
	@AGENT_SKILLS_REPO_URL='$(GUHCAMPOS_AGENT_SKILLS_REPO_URL)' \
	AGENT_SKILLS_REPO_DIR='$(GUHCAMPOS_AGENT_SKILLS_REPO_DIR)' \
	AGENT_SKILLS_DIR='$(GUHCAMPOS_AGENT_SKILLS_DIR)' \
	bash ./scripts/link-agent-skills.bash

.PHONY: brew
_brew-install: ## install packages from Brewfile
	brew bundle --file=Brewfile

.PHONY: _run_tests
_run_tests: ## run the test suite in a fresh debian container
	@GUHCAMPOS_TEST_DEBIAN_IMAGE=$(GUHCAMPOS_TEST_DEBIAN_IMAGE) \
	bash ./scripts/run-tests.bash

# ################################################################################
# # sandboxed workspace users + per-user on-demand opencode agents. this creates
# # real macOS users and launchd daemons, so it is deliberately OPT-IN and NOT
# # part of the default goal.
# ################################################################################
# .PHONY: sandboxes sandboxes-check
# sandboxes: ## opt-in: set up sandboxed workspace users (macOS)
# 	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml $(SANDBOX_CONTEXT_ARGS)

# sandboxes-check:
# 	cd ansible && $(ANSIBLE) -i 'localhost,' -v -K sandbox-setup.playbook.yaml --check $(SANDBOX_CONTEXT_ARGS)

# .PHONY: sandbox
# sandbox: ## opt-in: set up one sandbox profile: make sandbox <profile>
# 	@profile="$(word 1,$(filter-out sandbox,$(MAKECMDGOALS)))"; \
# 	if [ -z "$$profile" ]; then \
# 		echo "usage: make sandbox <sandbox-name> (configured under sandboxes in config.yaml)" >&2; \
# 		exit 1; \
# 	fi; \
# 	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml -e "sandbox_profile=$$profile" $(SANDBOX_CONTEXT_ARGS)

# # swallow the profile name passed after `make sandbox <profile>` so make does
# # not try to run it as a target
# %:
# 	@:
