.DEFAULT_GOAL := help
SCOPE ?= ios
export BASE

.PHONY: help setup check backend-start backend-stop backend-reset backend-serve

help:
	@printf '%s\n' \
	  'make setup [SCOPE=ios|backend|admin]  Prepare this checkout; preserve existing env files' \
	  'make check [SCOPE=ios|ui|backend|db|admin|workflow]  Run the selected checks' \
	  'make check SCOPE=ui BASE=origin/main  Select journeys from committed and pending changes' \
	  'make check SCOPE=db  RESET local data, then run SQL and HTTP integration checks' \
	  'make backend-start|backend-stop|backend-reset|backend-serve  Queue shared local operations' \
	  'See docs/development.md and docs/releasing.md for staging and TestFlight.'

setup:
	@./scripts/setup.sh "$(SCOPE)"

check:
	@./scripts/check.sh "$(SCOPE)"

backend-start:
	@python3 scripts/with-backend-lock.py supabase start

backend-stop:
	@python3 scripts/with-backend-lock.py supabase stop

backend-reset:
	@python3 scripts/with-backend-lock.py supabase db reset

backend-serve:
	@python3 scripts/with-backend-lock.py supabase functions serve
