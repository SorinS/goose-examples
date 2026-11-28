# goose_examples Makefile
#
#   make test      run every example (see scripts/run_all.py) and compare output
#   make build     build every example natively into build/<chapter>/<name>
#   make check     goose format --check, fun's generated modules checked, then goose check on every example
#   make format    goose format every example in place
#   make clean     remove build/
#
# The gslib examples declare gslib from GitHub, pinned to a commit. To test
# them against a local checkout instead, pass GSLIB:
#
#   make test GSLIB=../gslib.git
#
# The compiler: GOOSE, else goose on PATH, else ../goose.git/build/goose.

ROOT     := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
PYTHON   ?= python3
GOOSE    ?= $(or $(shell command -v goose 2>/dev/null),$(abspath $(ROOT)/../goose.git/build/goose))
JOBS     ?= 4
GSLIB    ?=
export GOOSE

CHAPTERS := $(sort $(wildcard $(ROOT)/[0-9][0-9]-*))
SOURCES  := $(shell find $(CHAPTERS) -name '*.goose')
# fun's modules that scripts/gen.py writes: checked against the generator,
# not reformatted.
GENERATED := $(addprefix $(ROOT)/10-functional/pkgs/fun/,option.goose result.goose either.goose either3.goose either4.goose either5.goose)
FORMATTED := $(filter-out $(GENERATED),$(SOURCES))
RUN_ALL  := $(PYTHON) $(ROOT)/scripts/run_all.py -j $(JOBS) $(if $(GSLIB),--gslib $(GSLIB))

.PHONY: test build check format clean

test:
	$(RUN_ALL)

build:
	$(RUN_ALL) --build-only

check:
	@$(GOOSE) format --check $(FORMATTED) && echo "$(words $(FORMATTED)) files formatted"
	$(PYTHON) $(ROOT)/10-functional/pkgs/fun/scripts/gen.py --check
	$(RUN_ALL) --check-only

format:
	$(GOOSE) format $(FORMATTED)

clean:
	rm -rf $(ROOT)/build
