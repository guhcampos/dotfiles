SHELL := /bin/bash
ANSIBLE := /opt/homebrew/bin/ansible-playbook

AGENT_SKILLS_REPO_URL ?= https://github.com/guhcampos/guhcampos-skills.git
AGENT_SKILLS_REPO_DIR ?= $(HOME)/.local/share/guhcampos-skills
AGENT_SKILLS_DIR ?= $(HOME)/.agents/skills

################################################################################
# layout:
#   dotfiles/   per-user configuration, symlinked into $HOME by scripts/link-dotfiles.sh
#   ansible/    sandbox profiles: headless accounts + per-profile on-demand
#               opencode agents (see ansible/README.md). profiles are named
#               after the NATO phonetic alphabet to keep this repository free
#               of employer/project names.
################################################################################
.PHONY: all workstation dotfiles skills
all: workstation

workstation: dotfiles skills brew

MAINTENANCE_BIN := $(HOME)/.local/bin/workstation-maintenance
MAINTENANCE_SCRIPT := $(CURDIR)/scripts/workstation-maintenance

dotfiles: $(MAINTENANCE_BIN)
	./scripts/link-dotfiles.sh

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
.PHONY: sandboxes
sandboxes:
	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml

.PHONY: sandbox
sandbox:
	@profile="$(word 1,$(filter-out sandbox,$(MAKECMDGOALS)))"; \
	if [ -z "$$profile" ]; then \
		echo "usage: make sandbox <profile> (one of: alfa bravo charlie)" >&2; \
		exit 1; \
	fi; \
	cd ansible && $(ANSIBLE) -i 'localhost,' -K sandbox-setup.playbook.yaml -e "sandbox_profile=$$profile"

# swallow the profile name passed after `make sandbox <profile>` so make does
# not try to run it as a target
%:
	@:


.DEFAULT_GOAL := dotfiles
