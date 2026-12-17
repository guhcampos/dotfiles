# guhcampos dotfiles

This repository bootstraps a new workstation, configuring it to my taste. Currently it supports
mostly MacOS workstations, since I haven't worked on a Linux machine for a while, but the idea is
to support any UNIX operating system.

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

# to provision the default machine configuration:
make

# there's a help section for our Makefile:
make help

basic                    bootstrap a new machine with basic settings: dotfiles and shell configuration
full                     bootstrap a new machine and install managed applications
full-ai                  bootstrap a new machine, including AI configuration
ai                       provision AI configuration: skills, `USER.md`, `AGENTS.md`, etc.
sandboxes                provision all configured sandboxes with ansible
sandbox                  provision a specific sandbox: `make sandbox potato`
help                     show available targets
help-full                show available targets - including private targets
```

## FEATURES

### BASIC (`dotfiles`)

This is your classic _"just the dotfiles please"_ option. It will just install my collection of
`dotfiles` in the system at their default locations. This is mostly compliant with `XDG_CONFIG_HOME`.

#### USAGE

```bash
make basic
```


### AI WORKSTATION

This repository can _optionaly_ deploy a set of AI configuration useful to bootstrap an AI
workstation or work laptop.

#### USAGE

```bash
make full-ai
````

This will clone and deploy my [guhcampos-skills](https://github.com/guhcampos/guhcampos-skills):
a collection of my generally useful Agent Skills, alongside `AGENTS.md` and `USER.md` files in your
`$HOME` directory.

By default, the repository will be cloned into the same directory containing this repo and each
individual skill will be symlinked into `$HOME/.agents/skills`.

>[!NOTE]
> Skills in `guhcampos-skills` are split into directories, representing categories, these will be
> flattened out when linked into `$HOME/.agents/skills` to ensure compatibility with Zed and Claude
> Code, which don't recursively search skill directories.

#### INSTALLING AND MANAGING SKILLS

The skill installation is optional:

```bash
make skills
````

All skills will be installed by default, but you can control this behavior filtering out individual
skills or whole categories using a configuration file. See [CONFIGURATION](#configuration) for details.

### WORKSTATION MAINTENANCE

`workstation-maintenance` is an entrypoint script designed to execute every morning when I login or
resume my machine. On a Mac, it's installed as a `launchd` agent.

The script executes a series of small self-contained tasks. By default it will execute all tasks,
but it may be launched with just a particular task, examples:

```bash
# executes all tasks
workstation-maintenance all

# executes just the homebrew-upgrade task
workstation-maintenance homebrew-upgrade
```

#### HEALTHCHECK

The `workstation-maintenance` script can report execution status to [healthchecks.io](https://healthchecks.io).

When a `WORKSTATION_MAINTENANCE_HEALTHCHECK_URL` is provided, executions report their status to:

- `/start` when the run begins,
- `/fail` when it exits with errors,
- the bare URL when completed successfully.

Pings fail silently, and when no URL is configured, no pings are attempted.

#### TASKS

Each task is an individual script that may be executed independently if desired.

##### `homebrew-upgrade`

This task ensures all applications installed with [`brew`](https://brew.sh) are up-to-date, including
`brew` itself, and records the current state to [`Brewfile`](./Brewfile)

Casks that self-update (`auto_updates`) are deliberately left out of `brew upgrade`.

##### `git-repo-maintenance`

> [!NOTE]
> for the purposes of git branch naming "main" means whatever is the main branch for that particular
> repository, usually `main` but often still `master`

This task searches a list of folders for direct child folders which are `git` repositories and runs
a series of housekeeping tasks:

- execute `git fetch` to collect updates from remote branches
- try to `git rebase` on the currently checked out branch, then aborts and logs an error if it can't
  do it automatically
- cleanup `worktrees` for which `HEAD` has already been merged to the main branch
- cleanup `branches` for which `HEAD` has already been merged to the main branch
- executes `git gc --aggressive` on the repository to tidy it up

#### ERROR HANDLING

All errors are simply ignored and logged into `~/.local/state/workstation-maintenance/error.log`,
which is overwritten on every execution: it always reflects the latest run.

### WORKSPACE SANDBOXES

#### USAGE

```bash
make sandbox <sandbox-name>
# or
make sandboxes
```

My workstation setup employs multiple _Workspace Sandboxes_ : dedicated user accounts for each
workspace environment I work on: each _sandbox_ gets its own UNIX `user` and `group`, and my own
user gets added to all groups. Each user's `$HOME` directory and eventual shared directories have
group-write permissions so I can work on these sandboxes from the outside, but processes executing
in the sandbox run as their own.

This is more lightweight than having to maintain dev-containers, as it does not require any software
to be installed, services to be started or mounts to be configured, and it's sufficient for
executing an AI agent within the sandboxes with peace of mind that it won't touch anything it's not
supposed to.

 Each `sandbox`  gets a codename, so I can keep this repository public without
 giving away any projects or employers I might be working on at the moment.

>[!Note]
> Codenames use the [NATO Phonetic Alphabet](https://en.wikipedia.org/wiki/NATO_phonetic_alphabet) -
I know I'm **Brazilian**, but these are the most generic names I could think of, and calling them
anything else would potentially give hints about the project nature, which we want to avoid.

#### EXAMPLE

Say I've got a new Mac and I'm going to be working on projects `alpha`, `charlie` and `zulo` on that
machine, I can just do:

```bash
make sandboxes alpha charlie zulo
```

and three users will be created on this machine, each with their own `$HOME` directories, dotfiles,
keychains and completely isolated from each other by filesystem permissions and ACLS. I get write
access to all their `$HOME` directories, so I can jump into each and work on them with complete
isolation.

#### AI AGENTS

Each `sandbox` also gets its own AI Agent: an instance of `opencode` that runs as their uid using
their own credentials - and to which I can connect to from my own shell or using opencode http,
making it very easy to also do agentic coding with the proper isolation.

On a mac, the `opencode serve` instance for each `sandbox` is automatically triggered by `launchd`
when a connection is first attempted. Connections can be initiated with:

for HTTP clients:

```bash
${HOME}/.local/bin/opencode-client <sandbox>
```

for ACP clients:

```bash
${HOME}/.local/bin/opencode-acp-client <sandbox>
```

>[!WARNING]
> The listeners are legacy `launchd` daemons, so macOS Background Task
> Management can disallow them. A disallowed listener loads after a deploy,
> but the next boot refuses it: connections then fail until you re-approve
> the items in System Settings → General → Login Items & Extensions (or run
> `sudo sfltool resetbtm`) and bootstrap them again. The
> `opencode-agents` maintenance task detects this state.


## CONFIGURATION

Some features require a bit of configuration, and a `config.yaml` will have been created under
`${XDG_CONFIG_HOME}/guhcampos/config.yaml` if it did not exist.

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
    git-repo-maintenance: # configuration for the `git-repo-maintenance` task
        repository_roots: # root directories to search for git repositories to keep in-sync
          - /Some/Repository/Root # all git repositories in this folder will be synced by the task

```
