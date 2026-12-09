MAKEFLAGS += --silent

.DEFAULT_GOAL := help

OPTIONS ?= --build --quiet-pull --force-recreate --no-color --remove-orphans
APP ?= web

.PHONY: help deploy init apply console destroy graph output plan providers show validate get fmt version build ci test healthcheck release clean

help: ## Show available targets
	@awk 'BEGIN { FS = ":.*## " } /^[[:alnum:]_ -]+:.*## / { printf "  %-64s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

deploy: ## Format, validate, and plan Terraform
	export ARM_CLIENT_SECRET="${ARM_CLIENT_SECRET:-fake-client-secret}"
	export ARM_SUBSCRIPTION_ID="${ARM_SUBSCRIPTION_ID:-00000000-0000-0000-0000-000000000000}"
	export ARM_CLIENT_ID="${ARM_CLIENT_ID:-00000000-0000-0000-0000-000000000000}"
	export ARM_TENANT_ID="${ARM_TENANT_ID:-00000000-0000-0000-0000-000000000000}"
	terraform init -upgrade
	terraform fmt -recursive
	terraform validate
	TF_LOG=${TF_LOG=:-debug} terraform plan

init: ## Initialize Terraform remote state
	[ -d .terraform ] || terraform $@

apply console destroy graph plan output providers show validate: init ## Run a Terraform command that requires initialized state
	terraform $@

get fmt version: ## Run a Terraform command without initialized state
	terraform $@

build: ## Build and start the application
	docker compose up $(OPTIONS) -d

ci test: ## Run Compose CI tests
	COMPOSE_FILE=compose.yml:compose.ci.yml DOCKER_BUILDKIT=1 \
							 docker compose up $(OPTIONS) --exit-code-from ci

healthcheck: ## Show the application container health check
	docker inspect $(APP) --format "{{ (index (.State.Health.Log) 0).Output }}"

release: ## Create and publish a release tag (eg. V=v0.0.1)
	 @[ "$(V)" ] && [ ! -z "$(GITHUB_TOKEN)" ] \
		 && read -p "Press enter to confirm and push tag $(V) to origin, <Ctrl+C> to abort ..." \
		 && git tag $(V) -m "release: $(V)" \
		 && git push origin $(V) -f \
		 && git fetch --tags --force --all -p \
		 && curl -H "Authorization: token $(GITHUB_TOKEN)" \
				-X POST	\
				-H "Accept: application/vnd.github.v3+json"	\
				https://api.github.com/repos/atrakic/$(shell basename $$PWD)/releases \
				-d "{\"tag_name\":\"$(V)\",\"generate_release_notes\":true}"

clean: ## Remove local containers, images, and Terraform state
	docker compose -f compose.yml -f compose.monitoring.yml rm -sf web-metrics
	docker compose -f compose.yml -f compose.monitoring.yml down --remove-orphans -v --rmi local
	rm -rf .terraform *.tfstate
