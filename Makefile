AS  := aarch64-linux-gnu-as
LD  := aarch64-linux-gnu-ld
ASFLAGS := -g
LDFLAGS :=						#	
TARGET := build/proyecto2

SRCS := src/main.s src/menu.s src/bmp.s src/filtros.s src/lsb.s
OBJS := $(patsubst src/%.s,build/%.o,$(SRCS))

.PHONY: all run clean

all: $(TARGET)

build/%.o: src/%.s
	@mkdir -p build
	$(AS) $(ASFLAGS) $< -o $@

$(TARGET): $(OBJS)
	@mkdir -p build
	$(LD) $(LDFLAGS) $(OBJS) -o $@     #aarch64-linux-gnu-gcc -g -static $^ -o $@
	
run: $(TARGET)
	qemu-aarch64 ./$(TARGET)

clean:
	rm -rf build

