PYTHON ?= python3

.PHONY: rule-docs check-rule-docs test-registry spec-review-summary
rule-docs:
	$(PYTHON) scripts/generate-rule-docs.py
check-rule-docs:
	$(PYTHON) scripts/generate-rule-docs.py --check
test-registry: check-rule-docs
	$(PYTHON) tests/test-registry.py
spec-review-summary:
	$(PYTHON) scripts/inventory-spec.py --summary ../autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org
