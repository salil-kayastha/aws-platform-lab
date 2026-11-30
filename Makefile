STACK ?= bootstrap
TF    := terraform -chdir=$(STACK)

.PHONY: help fmt validate plan apply destroy local-up local-down local-apply local-destroy

help: ## Show targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-14s %s\n", $$1, $$2}'

fmt: ## Format all Terraform files
	terraform fmt -recursive

validate: ## Validate a stack without touching any backend (STACK=bootstrap)
	$(TF) init -backend=false -input=false >/dev/null && $(TF) validate

plan: ## Plan against real AWS
	$(TF) init -input=false && $(TF) plan -out=tfplan

apply: ## Apply the saved plan
	$(TF) apply tfplan

destroy: ## Destroy a stack (never run on bootstrap unless you mean it)
	$(TF) destroy

# --- LocalStack (free, local AWS emulator) ---------------------------------
# Needs Docker and `pip install terraform-local` (provides `tflocal`).

local-up: ## Start LocalStack
	docker compose -f docker-compose.localstack.yml up -d

local-down: ## Stop LocalStack (state is discarded)
	docker compose -f docker-compose.localstack.yml down

local-apply: ## Apply bootstrap against LocalStack
	cd bootstrap && tflocal init -backend=false -input=false && tflocal apply -var-file=localstack.tfvars -auto-approve

local-destroy: ## Destroy bootstrap on LocalStack
	cd bootstrap && tflocal destroy -var-file=localstack.tfvars -auto-approve
