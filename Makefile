ASM      := nasm
ASMFLAGS := -f elf64 -g -F dwarf -w+all -w-reloc-rel-dword
LD       := ld
LDFLAGS  := -pie -dynamic-linker /lib64/ld-linux-x86-64.so.2 -z noexecstack -z relro -z now

BUILD_DIR := build

SRCS   := $(wildcard */server.asm)
STAGES := $(patsubst %/server.asm,%,$(SRCS))
OBJS   := $(patsubst %.asm,$(BUILD_DIR)/%.o,$(SRCS))
BINS   := $(patsubst %,$(BUILD_DIR)/%/server,$(STAGES))
DEPS   := $(OBJS:.o=.d)
RUNS   := $(addprefix run-,$(STAGES))

.PHONY: all clean $(RUNS)
.SECONDARY: $(OBJS)

all: $(BINS)

$(BUILD_DIR)/%/server: $(BUILD_DIR)/%/server.o
	$(LD) $(LDFLAGS) -o $@ $<

$(BUILD_DIR)/%.o: %.asm
	@mkdir -p $(@D)
	$(ASM) $(ASMFLAGS) -MD $(@:.o=.d) -MP -o $@ $<

$(RUNS): run-%: $(BUILD_DIR)/%/server
	./$<

clean:
	rm -rf $(BUILD_DIR)

-include $(DEPS)

