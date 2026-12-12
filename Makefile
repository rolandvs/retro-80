# Makefile for 8085 assembly with z88dk-z80asm
#
#   make                      build src/$(NAME).asm -> build/$(NAME).bin .hex .lis .sym
#   make NAME=foo             build src/foo.asm instead
#   make NAME=foo MODULES="io.asm util.asm"
#                             also link these extra modules from src/
#   make clean                remove build/
#   make foo                  same as make NAME=foo (several names allowed)
#   make V=1 ...              show the full commands (for debugging)
#   make help                 show usage and current settings

# No built-in rules: make must never fall back to cc/clang
MAKEFLAGS += --no-builtin-rules
.SUFFIXES:

# Quiet by default: short status lines only. V=1 shows every command.
ifeq ($(V),1)
Q    :=
SAY  := @true
else
Q    := @
SAY  := @echo
endif

AS      := z88dk-z80asm
CPU     := 8085
SRC_DIR := src
BUILD   := build

# Program to build: src/$(NAME).asm
NAME    := uout_8085
# Extra modules to link with it (file names in src/), empty = none
MODULES :=

ASFLAGS := -m$(CPU) -b -l -s

# Intel HEX conversion
TOOLS    := tools
PYTHON   := python3
BIN2HEX  := $(TOOLS)/bin2ihex.py
# Load address of the binary: must match the ORG in src/$(NAME).asm.
# Use 4000h or 0x4000 here; $ and # have special meaning in a Makefile.
LOAD_ADDR := 0000h

# Main module first: it names the .bin and sets the ORG
ASM     := $(NAME).asm $(MODULES)
BIN     := $(BUILD)/$(NAME).bin
HEX     := $(BUILD)/$(NAME).hex

# Any file in src/ can be pulled in with INCLUDE, so a change to any of it
# triggers a rebuild. Make cannot handle spaces in file names, so those
# files are left out of the check (they are still copied) and you get a warning.
SRC_DEPS := $(shell find $(SRC_DIR) -type f ! -name '* *' 2>/dev/null)
SPACED   := $(shell find $(SRC_DIR) -name '* *' 2>/dev/null)
ifneq ($(SPACED),)
$(warning file names with spaces in $(SRC_DIR)/ are not tracked: rename them)
endif

# Assembly happens in a temporary work folder; only these outputs are kept
WORK    := $(BUILD)/.work-$(NAME)
OUTS    := $(NAME).bin $(ASM:.asm=.lis) $(ASM:.asm=.sym)

.PHONY: all clean help

all: $(BIN) $(HEX)

# A program name given as target (make foo, or make foo.asm) builds it
# as if NAME=foo was given
NAMES := $(filter-out all clean help $(BUILD)/%,$(MAKECMDGOALS))
.PHONY: $(NAMES)
$(NAMES):
	@$(MAKE) --no-print-directory NAME=$(@:.asm=) all

# Size, 32-bit sum of all bytes and CRC-32 (zlib/PKZIP, same as `crc32` on macOS) of the .bin
BININFO := "import sys,zlib; d=open(sys.argv[1],'rb').read(); \
print('  INFO  %d bytes (%04Xh)  SUM32 %08Xh  CRC32 %08Xh' % \
(len(d), len(d), sum(d) & 0xFFFFFFFF, zlib.crc32(d) & 0xFFFFFFFF))"

# Intel HEX from the binary; a failed conversion leaves no half-written .hex
$(HEX): $(BIN) $(BIN2HEX) Makefile
	$(SAY) "  HEX   $(notdir $@)  (load address $(LOAD_ADDR))"
	$(Q)$(PYTHON) $(BIN2HEX) $< $(LOAD_ADDR) > $@ || { rm -f $@; exit 1; }
	$(Q)$(PYTHON) -c $(BININFO) $<

# src/ is copied into a temporary work folder and assembled there, so
# src/ stays clean and INCLUDE finds every file. The .bin, .lis and .sym
# are moved to build/ and the work folder is deleted, even if assembly
# fails. On failure the .bin and .hex are deleted, so nothing stale is left.
$(BIN): $(SRC_DEPS) Makefile | $(BUILD)
	@for f in $(ASM); do test -f $(SRC_DIR)/$$f || { echo "error: $(SRC_DIR)/$$f not found"; exit 1; }; done
	$(SAY) "  ASM   $(strip $(ASM))  (CPU $(CPU))"
	$(Q)rm -rf $(WORK) && mkdir -p $(WORK) && cp -R $(SRC_DIR)/. $(WORK)/
	$(Q)(cd $(WORK) && $(AS) $(ASFLAGS) $(ASM)); rc=$$?; \
	for f in $(OUTS); do if [ -f $(WORK)/$$f ]; then mv -f $(WORK)/$$f $(BUILD)/; fi; done; \
	rm -rf $(WORK); \
	[ $$rc -eq 0 ] || rm -f $(BIN) $(HEX); exit $$rc

$(BUILD):
	$(Q)mkdir -p $@

help:
	@echo "Usage: make [target] [VAR=value ...]"
	@echo ""
	@echo "Targets:"
	@echo "  all          build src/NAME.asm (default)"
	@echo "  <name>       build src/<name>.asm, same as NAME=<name> (several allowed)"
	@echo "  clean        remove $(BUILD)/"
	@echo "  help         show this help"
	@echo ""
	@echo "Variables (current value):"
	@echo "  NAME=$(NAME)"
	@echo "               program to build: src/NAME.asm"
	@echo "  MODULES=$(MODULES)"
	@echo "               extra modules from src/ to link, e.g. MODULES=\"io.asm util.asm\""
	@echo "  CPU=$(CPU)"
	@echo "               target CPU: 8085, 8080, z80, ..."
	@echo "  LOAD_ADDR=$(LOAD_ADDR)"
	@echo "               load address for the .hex, must match ORG (use 4000h or 0x4000)"
	@echo "  V=1          show full commands (debugging)"
	@echo ""
	@echo "Output in $(BUILD)/: NAME.bin  NAME.hex  NAME.lis  NAME.sym"
	@echo "  plus a line with size, SUM32 (byte sum) and CRC32 of the .bin"
	@echo ""
	@echo "Changed CPU or LOAD_ADDR on the command line? Add -B to force a rebuild."
	@echo ""
	@echo "Examples:"
	@echo "  make zmon CPU=z80"
	@echo "  make NAME=zmon LOAD_ADDR=0x4000 -B"
	@echo "  make V=1 zmon"

clean:
	$(SAY) "  CLEAN $(BUILD)/"
	$(Q)rm -rf $(BUILD)
