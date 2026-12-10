.PHONY: check format

LIZARD_MAX_CCN := 10
LIZARD_MAX_LENGTH := 50

check:
	stylua --check .
	selene .
	lizard -l lua -w -C $(LIZARD_MAX_CCN) -L $(LIZARD_MAX_LENGTH) lua plugin

format:
	stylua .
