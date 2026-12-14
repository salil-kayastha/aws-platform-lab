STACK ?= bootstrap
TF    := terraform -chdir=$(STACK)

# Every stack except bootstrap uses a partial S3 backend; bucket/region come from backend.hcl.
BACKEND_CONFIG := $(if $(filter-out bootstrap,$(STACK)),-backend-config=../backend.hcl)

.PHONY: help fmt validate test plan apply destroy local-up local-down local-apply local-destroy

help: ## Show targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-14s %s\n", $$1, $$2}'

fmt: ## Format all Terraform files
	terraform fmt -recursive

validate: ## Validate a stack without touching any backend (STACK=bootstrap)
	$(TF) init -backend=false -input=false >/dev/null && $(TF) validate

test: ## Run plan-only tests with a mocked provider (STACK=network)
	$(TF) init -backend=false -input=false >/dev/null && $(TF) test

plan: ## Plan against real AWS
	$(TF) init -input=false $(BACKEND_CONFIG) && $(TF) plan -out=tfplan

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

local-apply: ## Apply a stack against LocalStack (STACK=network)
	cd $(STACK) && tflocal init -backend=false -input=false && tflocal apply -var-file=localstack.tfvars -auto-approve

local-destroy: ## Destroy a stack on LocalStack
	cd $(STACK) && tflocal destroy -var-file=localstack.tfvars -auto-approve
