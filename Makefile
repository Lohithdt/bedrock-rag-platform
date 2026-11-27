VARS ?= envs/sandbox.tfvars
PORT ?= 8000

.PHONY: install test run probe proof up down ip fmt

install:            ## install app + test deps
	pip install -q -r app/requirements.txt pytest httpx ruff

test:               ## unit + API tests (no AWS needed)
	ruff check app tests && pytest -q

run:                ## run the API locally / in CloudShell / in a lab notebook terminal
	uvicorn app.main:app --host 0.0.0.0 --port $(PORT)

probe:              ## check what the current AWS sandbox allows
	bash scripts/probe.sh

proof:              ## hit the running API and save evidence to docs/proof/
	bash scripts/proof.sh http://127.0.0.1:$(PORT)

up:                 ## deploy to ECS Fargate with OpenTofu
	cd infra && tofu init -input=false && tofu apply -auto-approve -var-file=$(VARS)

ip:                 ## print the running task's public IP
	cd infra && eval "$$(tofu output -raw get_public_ip)"

down:               ## destroy everything
	cd infra && tofu destroy -auto-approve -var-file=$(VARS)

fmt:
	cd infra && tofu fmt -recursive
