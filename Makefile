.PHONY: check format

check:
	stylua --check .

format:
	stylua .
