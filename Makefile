SHELL := /bin/bash
ANSIBLE := /opt/homebrew/bin/ansible-playbook

AGENT_SKILLS_REPO_URL ?= https://github.com/guhcampos/guhcampos-skills.git
AGENT_SKILLS_REPO_DIR ?= $(HOME)/.local/share/guhcampos-skills
AGENT_SKILLS_DIR ?= $(HOME)/.agents/skills
# Optional private source tree containing USER.md and <sandbox>/AGENTS.md.
# Standalone dotfiles installations do not assume that directory exists.
SANDBOX_CONTEXT_DIR ?=
SANDBOX_CONTEXT_ARGS = $(if $(SANDBOX_CONTEXT_DIR),-e "sandbox_context_dir=$(SANDBOX_CONTEXT_DIR)")

# Optional private config to link as ~/.config/guhcampos/config.yaml.
# Standalone dotfiles installations seed from config.yaml.example instead.
WORKSTATION_CONFIG ?=

.PHONY: all workstation dotfiles skills
all: workstation

workstation: dotfiles skills brew

MAINTENANCE_BIN := $(HOME)/.local/bin/workstation-maintenance
MAINTENANCE_SCRIPT := $(CURDIR)/scripts/workstation-maintenance

dotfiles: $(MAINTENANCE_BIN)
	WORKSTATION_CONFIG='$(WORKSTATION_CONFIG)' ./scripts/link-dotfiles.sh

$(MAINTENANCE_BIN): $(MAINTENANCE_SCRIPT)
	@mkdir -p $(@D)
	ln -sfn $< $@

skills:
	AGENT_SKILLS_REPO_URL='$(AGENT_SKILLS_REPO_URL)' \
	AGENT_SKILLS_REPO_DIR='$(AGENT_SKILLS_REPO_DIR)' \
	AGENT_SKILLS_DIR='$(AGENT_SKILLS_DIR)' \
	bash ./scripts/link-agent-skills.sh

.PHONY: brew
brew:
	brew bundle --file=Brewfile

################################################################################
# sandboxed workspace users + per-user on-demand opencode agents. this creates
# real macOS users and launchd daemons, so it is deliberately OPT-IN and NOT
# part of the default goal.
################################################################################
.PHONY: sandboxes sandboxes-check
sandboxes:
	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml $(SANDBOX_CONTEXT_ARGS)

sandboxes-check:
	cd ansible && $(ANSIBLE) -i 'localhost,' -v -K sandbox-setup.playbook.yaml --check $(SANDBOX_CONTEXT_ARGS)

.PHONY: sandbox
sandbox:
	@profile="$(word 1,$(filter-out sandbox,$(MAKECMDGOALS)))"; \
	if [ -z "$$profile" ]; then \
		echo "usage: make sandbox <sandbox-name> (configured under sandboxes in config.yaml)" >&2; \
		exit 1; \
	fi; \
	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml -e "sandbox_profile=$$profile" $(SANDBOX_CONTEXT_ARGS)

# swallow the profile name passed after `make sandbox <profile>` so make does
# not try to run it as a target
%:
	@:


.DEFAULT_GOAL := dotfiles
