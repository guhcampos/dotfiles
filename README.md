# guhcampos dotfiles

This repository bootstraps a new workstation, configuring it to my taste. Currently it supports mostly MacOS workstations, since I haven't worked on a Linux machine for a while, but the idea is to support any UNIX operating system.

## Installation

### Requirements

Bootstrapping a new machine has a couple requirements:

- [`brew`](https://brew.sh)
- [`make`](https://www.gnu.org/software/make)

So if this is a brand new machine, you probably want to install them:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install make
```

Then deploy a new workstation from scratch:

```bash
make dotfiles
```

## FEATURES

### WORKSPACE SANDBOXES

My workstation setup employs multiple _Workspace Sandboxes_ : dedicated user accounts for each workspace environment I work on: each _sandbox_ gets its own UNIX `user` and `group`, and my own user gets added to all groups. Each user's `$HOME` directory and eventual shared directories have group-write permissions so I can work on these sandboxes from the outside, but processes executing in the sandbox run as their own.

This is more lightweight than having to maintain dev-containers, as it does not require any software to be installed, services to be started or mounts to be configured, and it's sufficient for executing an AI agent within the sandboxes with peace of mind that it won't touch anything it's not supposed to.

 Each `sandbox`  gets a codename, so I can keep this repository public without giving away any projects or employers I might be working on at the moment.

>[!Note]
> Codenames use the [NATO Phonetic Alphabet](https://en.wikipedia.org/wiki/NATO_phonetic_alphabet) - I know I'm **Brazilian**, but these are the most generic names I could think of, and calling them anything else would potentially give hints about the project nature, which we want to avoid.

#### EXAMPLE

Say I've got a new Mac and I'm going to be working on projects `alpha`, `charlie` and `zulo` on that machine, I can just do:

```bash
make sandboxes alpha charlie zulo
```

and three users will be created on this machine, each with their own `$HOME` directories, dotfiles, keychains and completely isolated from each other by filesystem permissions and ACLS. I get write access to all their `$HOME` directories, so I can jump into each and work on them with complete isolation.

#### AI AGENTS

Each `sandbox` also gets its own AI Agent: an instance of `opencode` that can be served using their credentials and to which I can connect to from my own shell or from the web, making it very easy to also do agentic coding with the proper isolation.

On a mac, the `opencode serve` instance for each `sandbox` is automatically triggered by `launchd` when a connection is first attempted. Connections can be initiated with:

for HTTP clients:

```bash
${HOME}/.local/bin/opencode-client <sandbox>
```

for ACP clients:

```bash
${HOME}/.local/bin/opencode-acp-client <sandbox>
```

### LOCAL AGENT SKILLS

This repository can _optionaly_ deploy my [guhcampos-skills](https://github.com/guhcampos/guhcampos-skills), a collection of my generally useful Agent Skills.

By default, the repository will be cloned into `$HOME/.local/share/guhcampos-skills` and each individual skill will be symlinked into `$HOME/.agents/skills`.

>[!note]
> Skills in `guhcampos-skills` are split into directories, representing categories, these will be flattened out when linked into `$HOME/.agents/skills` to ensure compatibility with Zed and Claude Code, which don't recursively search skill directories.

#### INSTALLING AND MANAGING SKILLS

The skill installation is optional:

```bash
make skills
````

All skills will be installed by default, but you can control this behavior filtering out individual skills or whole categories using a configuration file. See [CONFIGURATION](#configuration) for details.

### WORKSTATION MAINTENANCE

`workstation-maintenance` is an entrypoint script designed to execute every morning when I login or resume my machine. On a Mac, it's installed as a `launchd` agent.

The script executes a series of small self-contained tasks. By default it will execute all tasks, but it may be launched with just a particular task, examples:

```bash
# executes all tasks
workstation-maintenance all

# executes just the homebrew-upgrade task
workstation-maintenance homebrew-upgrade
```

#### HEALTHCHECK

When a [healthchecks.io](https://healthchecks.io) ping URL is configured, every execution reports its status to it: `/start` when the run begins, `/fail` when it exits with errors, and the bare URL when it completes successfully. Pings fail silently, and when no URL is configured the script behaves exactly the same without pinging anything.

The URL is read from `maintenance.healthchecks.url` in the configuration file (see [CONFIGURATION](#configuration)), which keeps it out of this public repository and automatically available to the `launchd` agent. It may also be provided via the `WORKSTATION_HEALTHCHECK_URL` environment variable, which wins over the configured value.

When the `homebrew-upgrade` task finds pending updates for casks that self-update (`auto_updates`), which it deliberately skips upgrading (see [TASKS](#tasks)), that list is sent as the ping body, so it shows up alongside the run status in the healthchecks.io dashboard.

#### TASKS

Each task is an individual script that may be executed independently if desired.

##### `homebrew-upgrade`

This simple task simply ensures all my applications installed with [`brew`](https://brew.sh) are up-to-date, including `brew` itself, and records the current state to [`Brewfile`](./Brewfile)

Casks that self-update (`auto_updates`) are deliberately left out of `brew upgrade`: they can require interactive `sudo` prompts that a `launchd` execution cannot provide, and they keep themselves current when their apps launch anyway. Pending ones are recorded to `~/.local/state/workstation-maintenance/pending-updates` and reported through the [HEALTHCHECK](#healthcheck) ping body.

##### `git-repo-maintenance`

> [!note]
>  for the purposes of git branch naming "main" means whatever is the main branch for that particular repository, usually `main` but often still `master`


This task searches a list of folders for direct child folders which are `git` repositories and runs a series of housekeeping tasks:
- run `git fetch` to collect updates to the main branch
- try to `git rebase` on the currently checked out branch, then aborts and logs an error if it can't do it automatically
- cleanup `branches` for which `HEAD` has already been merged to the main branch
- cleanup `worktrees` for which `HEAD` has already been merged to the main branch
- executes `git gc --aggressive` on the repository to tidy it up

#### ERROR HANDLING

All errors are simply ignored and logged into `~/.local/state/workstation-maintenance/error.log`, which is overwritten on every execution: it always reflects the latest run. Since every execution also reports its status to [HEALTHCHECK](#healthcheck), the alert there is what triggers taking a look at the log, not the log itself.

## CONFIGURATION

Some features require a bit of configuration, and a `config.yaml` will have been created under `${XDG_CONFIG_HOME}/guhcampos/config.yaml` if it did not exist. When the `WORKSTATION_CONFIG` variable points at an existing file (the workstation workspace does this), it is linked there instead and an existing file is backed up first. The file should contain the necessary documentation to edit it, but here goes a sample:

```yaml
sandboxes: # configurations for the "Workspace Sandboxes" feature
  alfa: # sandbox name
    user: "alfa"  # unix user name
    group: "alfa" # unix group name
    uid: ""       # empty usees the next available uid
    gid: ""       # empty uses the next available gid
    color: "cyan" # a color for the terminal prompt chosen from starship supported values:
                  # - https://starship.rs/advanced-config/#style-strings

skills: # configuration for the "Local Agent Skills" feature
  disabled-categories: [] # prevent installing all skills within a category (the folders in `guhcampos-skills`)
  disabled-skills: []     # prevent installing a list of individual skills

maintenance: # configuration for the "Workstation Maintenance" feature
    healthchecks: # optional healthchecks.io ping reporting for every execution
        url: "" # healthchecks.io ping URL, e.g. https://hc-ping.com/<uuid> - leave empty to disable
    git-repo-maintenance: # configuration for the `git-repo-maintenance` task
        repository_roots: # root directories to search for git repositories to keep in-sync
          - /Some/Repository/Root # all git repositories in this folder will be synced by the task

```
