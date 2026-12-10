.PHONY: check format

check:
	stylua --check .
	selene .

format:
	stylua .
